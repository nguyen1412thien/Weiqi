import Foundation

extension OGSClient {
    // MARK: - Matchmaking & Challenges

    func friendlyHTTPError(statusCode: Int, data: Data) -> String {
        let lang = UserDefaults.standard.string(forKey: "weiqi.app.language") ?? "en"
        var message = ""
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let err = json["error"] as? String {
            message = err
        } else {
            message = String(data: data, encoding: .utf8) ?? ""
        }

        let lower = message.lowercased()
        if lower.contains("rank is too low") {
            return AppL10n.t(
                "Your rank is too low for this challenge.",
                "Mức rank của bạn chưa đủ để nhận lời thách đấu này.",
                lang: lang
            )
        }
        if lower.contains("rank is too high") {
            return AppL10n.t(
                "Your rank is too high for this challenge.",
                "Mức rank của bạn vượt quá giới hạn của lời thách đấu này.",
                lang: lang
            )
        }
        if !message.isEmpty {
            return message
        }
        return AppL10n.t("Request failed (HTTP \(statusCode)).", "Yêu cầu thất bại (HTTP \(statusCode)).", lang: lang)
    }

    func startQuickMatch(boardSize: BoardSize, speed: OGSSpeedPreset = .live, ruleset: OGSRuleset = .japanese) {
        guard connectionState == .connected else {
            ensureConnected()
            return
        }
        isSearchingMatch = true
        let uuid = UUID().uuidString.lowercased()
        let seekPayload: [String: Any] = [
            "uuid": uuid,
            "size_speed_options": [
                ["size": "\(boardSize.rawValue)x\(boardSize.rawValue)", "speed": speed.automatchSpeed]
            ],
            "lower_rank_diff": 6,
            "upper_rank_diff": 6,
            "rules": ["condition": "no-preference", "value": ruleset.rawValue],
            "time_control": ["condition": "no-preference", "value": ["system": speed.timeControlName]],
            "handicap": ["condition": "no-preference", "value": "enabled"]
        ]
        emit("automatch/seek", payload: seekPayload)
    }

    func cancelQuickMatch() {
        isSearchingMatch = false
        sendRaw("42[\"automatch/cancel\"]")
    }

    func createChallenge(options: OGSChallengeOptions) async throws {
        lobbyError = nil
        await syncCookiesFromWebKit()
        if csrfToken == nil { await refreshUIConfig() }

        var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/challenges/"))
        request.httpMethod = "POST"
        applyAuthHeaders(to: &request)

        var gameDict: [String: Any] = [
            "name": options.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Weiqi Match" : options.name,
            "width": options.boardSize.rawValue,
            "height": options.boardSize.rawValue,
            "rules": options.ruleset.rawValue,
            "ranked": options.ranked,
            "handicap": options.handicap,
            "private": options.isPrivate,
            "time_control": options.speed.timeControlName,
            "time_control_parameters": options.speed.timeControlParameters
        ]
        if let komi = options.komi {
            gameDict["komi"] = komi
            gameDict["komi_auto"] = "custom"
        } else {
            gameDict["komi_auto"] = "automatic"
        }

        let body: [String: Any] = [
            "game": gameDict,
            "challenger_color": options.challengerColor.rawValue,
            "min_ranking": -1000,
            "max_ranking": 1000
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OGSError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            lobbyError = friendlyHTTPError(statusCode: http.statusCode, data: data)
            throw OGSError.serverError(http.statusCode)
        }

        try registerCreatedChallenge(data, speed: options.speed)
    }

    func cancelCreatedChallenge() async {
        guard let challengeId = createdChallengeId else { return }
        await cancelChallenge(id: challengeId)
        if createdChallengeId == challengeId { clearCreatedChallenge() }
    }

    func cancelChallenge(id: Int) async {
        await syncCookiesFromWebKit()
        var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/challenges/\(id)/"))
        request.httpMethod = "DELETE"
        applyAuthHeaders(to: &request)
        if let (_, response) = try? await session.data(for: request),
           (response as? HTTPURLResponse)?.statusCode == 404 {
            removeUnavailableChallenge(id)
        }
        openChallenges.removeAll { $0.id == id }
    }

    func acceptChallenge(_ challenge: OGSChallenge) async throws {
        try await acceptChallenge(id: challenge.id)
    }

    func acceptChallenge(id: Int, invitation: OGSChallengeInvitation? = nil, sourceID: UUID? = nil) async throws {
        lobbyError = nil
        await syncCookiesFromWebKit()
        if csrfToken == nil { await refreshUIConfig() }

        let challengesPath = invitation == nil ? "api/v1/challenges" : "api/v1/me/challenges"
        var request = URLRequest(url: baseURL.appendingPathComponent("\(challengesPath)/\(id)/accept"))
        request.httpMethod = "POST"
        applyAuthHeaders(to: &request)
        request.httpBody = Data("{}".utf8)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OGSError.invalidResponse
        }
        if http.statusCode == 404 {
            removeUnavailableChallenge(id)
            throw OGSError.challengeUnavailable
        }
        guard (200..<300).contains(http.statusCode) else {
            lobbyError = friendlyHTTPError(statusCode: http.statusCode, data: data)
            throw OGSError.serverError(http.statusCode)
        }

        removeHandledChallenge(id)
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let gameId = json?["game"] as? Int ?? invitation?.gameId {
            announceGame(gameId, sourceID: sourceID)
        }
    }

    func removeUnavailableChallenge(_ id: Int) {
        removeHandledChallenge(id)
        lobbyError = OGSError.challengeUnavailable.localizedDescription
    }

    func removeHandledChallenge(_ id: Int) {
        handledChallengeIds.insert(id)
        openChallenges.removeAll { $0.id == id }
        if incomingChallenge?.id == id {
            incomingChallenge = nil
            incomingNotification = nil
        }
    }

    func searchPlayers(query: String) async throws -> [OGSUser] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        var components = URLComponents(url: baseURL.appendingPathComponent("api/v1/players/"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "username", value: trimmed)]
        var request = URLRequest(url: components.url!)
        applyAuthHeaders(to: &request)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw OGSError.invalidResponse
        }

        struct SearchResult: Decodable {
            let results: [OGSUser]
        }
        return (try? JSONDecoder().decode(SearchResult.self, from: data).results) ?? []
    }

    func challengePlayer(_ player: OGSUser, options: OGSChallengeOptions, sourceID: UUID? = nil) async throws {
        lobbyError = nil
        await syncCookiesFromWebKit()
        if csrfToken == nil { await refreshUIConfig() }

        var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/players/\(player.id)/challenge/"))
        request.httpMethod = "POST"
        applyAuthHeaders(to: &request)

        let matchName = options.name.trimmingCharacters(in: .whitespacesAndNewlines)
        var gameDict: [String: Any] = [
            "name": matchName.isEmpty ? "Weiqi vs \(player.username)" : matchName,
            "width": options.boardSize.rawValue,
            "height": options.boardSize.rawValue,
            "rules": options.ruleset.rawValue,
            "ranked": options.ranked,
            "handicap": options.handicap,
            "private": options.isPrivate,
            "time_control": options.speed.timeControlName,
            "time_control_parameters": options.speed.timeControlParameters
        ]
        if let komi = options.komi {
            gameDict["komi"] = komi
            gameDict["komi_auto"] = "custom"
        } else {
            gameDict["komi_auto"] = "automatic"
        }

        let body: [String: Any] = [
            "game": gameDict,
            "challenger_color": options.challengerColor.rawValue
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OGSError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            lobbyError = friendlyHTTPError(statusCode: http.statusCode, data: data)
            throw OGSError.serverError(http.statusCode)
        }

        try registerCreatedChallenge(data, speed: options.speed, sourceID: sourceID)
    }

    func registerCreatedChallenge(_ data: Data, speed: OGSSpeedPreset, sourceID: UUID? = nil) throws {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw OGSError.invalidResponse
        }
        let gameId = json["game"] as? Int ?? (json["game"] as? [String: Any])?["id"] as? Int
        if let challengeId = json["challenge"] as? Int ?? json["id"] as? Int {
            clearCreatedChallenge()
            createdChallengeId = challengeId
            pendingChallengeGameId = gameId
            pendingChallengeSourceID = sourceID
            keepsChallengeAlive = speed != .correspondence
            watchCreatedChallenge()
        } else if let gameId {
            announceGame(gameId, sourceID: sourceID)
        } else {
            throw OGSError.invalidResponse
        }
    }

    func watchCreatedChallenge() {
        guard connectionState == .connected, let challengeId = createdChallengeId,
              let gameId = pendingChallengeGameId else { return }
        if !connectedSocketGameIds.contains(gameId) {
            emit("game/connect", payload: ["game_id": gameId])
        }
        challengeKeepaliveTask?.cancel()
        guard keepsChallengeAlive else { return }
        challengeKeepaliveTask = Task { [weak self] in
            while let self, self.createdChallengeId == challengeId, !Task.isCancelled {
                self.emit("challenge/keepalive", payload: ["challenge_id": challengeId, "game_id": gameId])
                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }
            }
        }
    }

    func clearCreatedChallenge() {
        challengeKeepaliveTask?.cancel()
        challengeKeepaliveTask = nil
        if let gameId = pendingChallengeGameId, connectionState == .connected,
           !connectedSocketGameIds.contains(gameId) {
            emit("game/disconnect", payload: ["game_id": gameId])
        }
        createdChallengeId = nil
        pendingChallengeGameId = nil
        pendingChallengeSourceID = nil
        keepsChallengeAlive = false
    }

    func openAcceptedChallenge(gameId: Int) {
        guard gameId == pendingChallengeGameId else { return }
        let sourceID = pendingChallengeSourceID
        clearCreatedChallenge()
        announceGame(gameId, sourceID: sourceID)
    }


    func rematchName(for gameId: Int) -> String {
        "Weiqi Rematch #\(gameId)"
    }

    func requestRematch(in game: OGSGameSession, boardSize: BoardSize, ruleset: Ruleset, komi: Double) async {
        let opponentName = (game.localPlayerColor == .black) ? (game.whitePlayerName ?? "Opponent") : (game.blackPlayerName ?? "Opponent")
        guard let opponentId = game.opponentId else {
            game.gameError = "Match or opponent not available for rematch."
            return
        }
        let opponent = OGSUser(id: opponentId, username: opponentName, ranking: nil)
        var options = OGSChallengeOptions()
        options.name = rematchName(for: game.gameId)
        options.boardSize = boardSize
        options.ruleset = ruleset == .chinese ? .chinese : .japanese
        options.komi = komi
        do {
            try await challengePlayer(opponent, options: options, sourceID: game.id)
            game.rematchSent = true
        } catch {
            game.gameError = error.localizedDescription
        }
    }

    func acceptIncomingChallenge(in game: OGSGameSession? = nil) async {
        guard let invitation = incomingChallenge, !isRespondingToChallenge else { return }
        isRespondingToChallenge = true
        defer { isRespondingToChallenge = false }
        game?.gameError = nil
        lobbyError = nil
        do {
            try await acceptChallenge(id: invitation.id, invitation: invitation, sourceID: game?.id)
            deleteNotification(for: invitation)
        } catch OGSError.challengeUnavailable {
            deleteNotification(for: invitation)
            game?.gameError = OGSError.challengeUnavailable.localizedDescription
            lobbyError = OGSError.challengeUnavailable.localizedDescription
        } catch {
            game?.gameError = error.localizedDescription
            lobbyError = error.localizedDescription
        }
    }

    func declineIncomingChallenge(in game: OGSGameSession? = nil) async {
        guard let invitation = incomingChallenge,
              let accountId = currentUser?.id,
              !isRespondingToChallenge else { return }
        isRespondingToChallenge = true
        defer { isRespondingToChallenge = false }
        game?.gameError = nil
        lobbyError = nil

        do {
            await syncCookiesFromWebKit()
            if csrfToken == nil { await refreshUIConfig() }
            var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/me/challenges/\(invitation.id)"))
            request.httpMethod = "DELETE"
            applyAuthHeaders(to: &request)
            let (_, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw OGSError.invalidResponse
            }
            guard currentUser?.id == accountId else { return }
            if http.statusCode == 404 {
                removeUnavailableChallenge(invitation.id)
                game?.gameError = OGSError.challengeUnavailable.localizedDescription
            } else if (200..<300).contains(http.statusCode) {
                removeHandledChallenge(invitation.id)
            } else {
                throw OGSError.serverError(http.statusCode)
            }
            rememberDeclinedChallenge(invitation.id, accountId: accountId)
            deleteNotification(for: invitation)
        } catch {
            if currentUser?.id == accountId {
                let message = "Could not decline the challenge. \(error.localizedDescription)"
                game?.gameError = message
                lobbyError = message
            }
        }
    }

    func declinedChallengeKey(accountId: Int) -> String {
        "ogs.declinedChallengeIds.\(accountId)"
    }

    func rememberDeclinedChallenge(_ id: Int, accountId: Int) {
        let key = declinedChallengeKey(accountId: accountId)
        var ids = UserDefaults.standard.array(forKey: key) as? [Int] ?? []
        ids.removeAll { $0 == id }
        ids.append(id)
        UserDefaults.standard.set(Array(ids.suffix(128)), forKey: key)
    }

    func deleteNotification(for invitation: OGSChallengeInvitation) {
        if let notificationId = invitation.notificationId {
            emit("notification/delete", payload: ["notification_id": notificationId])
        }
    }

    func handleChallengeNotification(_ payload: [String: Any]) {
        if (payload["read"] as? Bool) == true { return }
        guard let id = payload["challenge_id"] as? Int,
              !handledChallengeIds.contains(id) else { return }
        if let accountId = currentUser?.id,
           let declinedIds = UserDefaults.standard.array(forKey: declinedChallengeKey(accountId: accountId)) as? [Int],
           declinedIds.contains(id) { return }
        let sender = payload["user"] as? [String: Any]
        let senderId = sender?["id"] as? Int ?? payload["user_id"] as? Int
        if let senderId, senderId == currentUser?.id { return }

        let senderName = sender?["username"] as? String ?? payload["user"] as? String ?? "Opponent"
        let game = payload["game"] as? [String: Any]
        let gameId = payload["game_id"] as? Int ?? game?["id"] as? Int
        let name = game?["name"] as? String ?? payload["game_name"] as? String ?? payload["name"] as? String
        let previousGames = gameSessions.values.filter {
            $0.gamePhase == .finished && senderId != nil && $0.opponentId == senderId
        }
        let rematchGameId = previousGames.first { name == rematchName(for: $0.gameId) }?.gameId
        incomingChallenge = OGSChallengeInvitation(
            id: id,
            notificationId: payload["id"] as? String,
            gameId: gameId,
            challengerName: senderName,
            rematchGameId: rematchGameId
        )
        incomingNotification = "Challenge received from \(senderName)"

        // Some OGS notifications include the game ID without the game name.
        if name == nil, let gameId, !previousGames.isEmpty {
            Task {
                await verifyRematchName(challengeId: id, gameId: gameId, previousGameIds: Set(previousGames.map(\.gameId)))
            }
        }
    }

    func verifyRematchName(challengeId: Int, gameId: Int, previousGameIds: Set<Int>) async {
        var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/games/\(gameId)"))
        applyAuthHeaders(to: &request)
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let game = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let name = game["name"] as? String ?? (game["gamedata"] as? [String: Any])?["name"] as? String,
              incomingChallenge?.id == challengeId,
              let previousGame = gameSessions.values.first(where: {
                  previousGameIds.contains($0.gameId) && $0.gamePhase == .finished && name == rematchName(for: $0.gameId)
              }) else { return }
        incomingChallenge?.rematchGameId = previousGame.gameId
    }


    func refreshIncomingChallenge() async {
        guard let accountId = currentUser?.id, accountId > 0, incomingChallenge == nil,
              let data = try? await fetchAccountData(path: "api/v1/me/challenges"),
              currentUser?.id == accountId, incomingChallenge == nil,
              let response = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let challenges = response["results"] as? [[String: Any]] else { return }
        for item in challenges {
            guard let receiver = item["challenged"] as? [String: Any],
                  receiver["id"] as? Int == accountId,
                  let sender = item["challenger"] as? [String: Any],
                  let id = item["id"] as? Int else { continue }
            var payload: [String: Any] = ["challenge_id": id, "user": sender]
            payload["game"] = item["game"]
            handleChallengeNotification(payload)
            if incomingChallenge != nil { break }
        }
    }


    func handleSeekGraphEvents(_ events: [[String: Any]]) {
        for item in events {
            guard let challengeId = item["challenge_id"] as? Int,
                  !handledChallengeIds.contains(challengeId) else { continue }
            if (item["delete"] as? Int) == 1 || (item["game_started"] as? Int) == 1 {
                openChallenges.removeAll { $0.id == challengeId }
                continue
            }

            let width = item["width"] as? Int ?? 19
            let height = item["height"] as? Int ?? 19
            let name = item["name"] as? String ?? "Match"
            let username = item["username"] as? String ?? "Player"
            let userId = item["user_id"] as? Int
            let ranked = item["ranked"] as? Bool ?? false
            let rules = item["rules"] as? String ?? "japanese"
            let komi = item["komi"] as? Double

            let challenge = OGSChallenge(
                id: challengeId,
                name: name,
                username: username,
                userId: userId,
                width: width,
                height: height,
                ranked: ranked,
                rules: rules,
                komi: komi
            )

            if let idx = openChallenges.firstIndex(where: { $0.id == challengeId }) {
                openChallenges[idx] = challenge
            } else {
                openChallenges.insert(challenge, at: 0)
            }
        }

        if openChallenges.count > 40 {
            openChallenges = Array(openChallenges.prefix(40))
        }
    }

}
