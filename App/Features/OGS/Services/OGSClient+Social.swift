import Foundation

extension OGSClient {
    // MARK: - Games, Spectate, SGF, Profile & Community

    func fetchMyGames() async throws -> [OGSGameSummary] {
        await syncCookiesFromWebKit()

        var active: [OGSGameSummary] = []
        if var comps = URLComponents(url: baseURL.appendingPathComponent("api/v1/me/games/"), resolvingAgainstBaseURL: false) {
            comps.queryItems = [URLQueryItem(name: "ended__isnull", value: "true")]
            if let url = comps.url {
                var req = URLRequest(url: url)
                applyAuthHeaders(to: &req)
                if let (activeData, resp) = try? await session.data(for: req),
                   let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                    active = parseGameListResponse(activeData)
                }
            }
        }

        var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/me/games/"))
        applyAuthHeaders(to: &request)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw OGSError.invalidResponse
        }
        let recent = parseGameListResponse(data)

        var seen = Set<Int>()
        var merged: [OGSGameSummary] = []
        for game in active + recent where seen.insert(game.id).inserted {
            merged.append(game)
        }
        return merged
    }

    func queryLiveGames() {
        guard connectionState == .connected else { return }
        emitWithAck("gamelist/query", payload: [
            "list": "live",
            "sort_by": "rank",
            "from": 0,
            "limit": 25
        ]) { [weak self] ackPayload in
            guard let self,
                  let dict = ackPayload as? [String: Any],
                  let results = dict["results"] as? [[String: Any]] else { return }
            self.liveGames = results.compactMap { item in
                guard let id = item["id"] as? Int else { return nil }
                let name = item["name"] as? String ?? "Game #\(id)"
                let width = item["width"] as? Int ?? 19
                let height = item["height"] as? Int ?? 19
                let black = (item["black"] as? [String: Any])?["username"] as? String ?? "Black"
                let white = (item["white"] as? [String: Any])?["username"] as? String ?? "White"
                return OGSGameSummary(id: id, name: name, width: width, height: height, blackUsername: black, whiteUsername: white, outcome: nil)
            }
        }
    }

    func fetchSGF(gameId: Int) async throws -> String {
        var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/games/\(gameId)/sgf"))
        applyAuthHeaders(to: &request)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let sgf = String(data: data, encoding: .utf8) else {
            throw OGSError.invalidResponse
        }
        return sgf
    }

    func fetchPlayerProfile(id: Int) async throws -> OGSPlayerProfile {
        var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/players/\(id)/"))
        applyAuthHeaders(to: &request)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw OGSError.invalidResponse
        }

        let username = json["username"] as? String ?? "Player"
        let ranking = json["ranking"] as? Double
        let country = json["country"] as? String
        let wins = json["wins"] as? Int ?? 0
        let losses = json["losses"] as? Int ?? 0
        return OGSPlayerProfile(id: id, username: username, ranking: ranking, wins: wins, losses: losses, country: country)
    }

    func fetchCommunityItems(kind: OGSCommunityKind) async throws -> [OGSCommunityItem] {
        let endpoint = baseURL.appendingPathComponent(kind.endpoint)
        let url = kind == .groups ? endpoint.appending(queryItems: [URLQueryItem(name: "ordering", value: "-member_count")]) : endpoint
        var request = URLRequest(url: url, timeoutInterval: 8)
        applyAuthHeaders(to: &request)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]] else {
            throw OGSError.invalidResponse
        }

        let ignoredCharacters = CharacterSet.whitespacesAndNewlines.union(.controlCharacters)
        return Array(results.lazy.compactMap { item -> OGSCommunityItem? in
            guard let id = item["id"] as? Int, id > 0,
                  let name = (item["name"] as? String)?.trimmingCharacters(in: ignoredCharacters),
                  !name.isEmpty else { return nil }
            let url = self.baseURL.appendingPathComponent("\(kind.pagePath)/\(id)")
            return OGSCommunityItem(id: id, name: name, url: url)
        }.prefix(20))
    }

    func connectLobbyChat() {
        wantsLobbyChat = true
        guard connectionState == .connected else {
            ensureConnected()
            return
        }
        guard !hasJoinedLobbyChat else { return }
        hasJoinedLobbyChat = true
        if let user = currentUser, let auth = chatAuth {
            emit("chat/connect", payload: [
                "auth": auth,
                "player_id": user.id,
                "username": user.username,
                "ranking": user.ranking ?? 0
            ])
        }
        emit("chat/join", payload: ["channel": "global-english"])
    }

    func sendLobbyChat(_ body: String) {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, connectionState == .connected else { return }
        emit("chat/send", payload: [
            "channel": "global-english",
            "message": trimmed,
            "type": "discussion"
        ])
    }

    func loadPrivateMessages(with playerId: Int) {
        guard connectionState == .connected else {
            ensureConnected()
            return
        }
        emit("chat/pm/load", payload: ["player_id": playerId])
    }

    func receivePrivateMessage(_ payload: [String: Any]) {
        guard let userId = currentUser?.id,
              let from = payload["from"] as? [String: Any], let fromId = from["id"] as? Int,
              let to = payload["to"] as? [String: Any], let toId = to["id"] as? Int,
              fromId == userId || toId == userId,
              let line = payload["message"] as? [String: Any],
              let id = line["i"] as? String, let text = line["m"] as? String,
              let timestamp = line["t"] as? Double else { return }
        let isOutgoing = fromId == userId
        let peerId = isOutgoing ? toId : fromId
        guard privateMessages[peerId]?.contains(where: { $0.id == id }) != true else { return }
        privateMessages[peerId, default: []].append(
            OGSPrivateMessage(id: id, text: text, sentAt: Date(timeIntervalSince1970: timestamp), isOutgoing: isOutgoing)
        )
        privateMessages[peerId]?.sort { $0.sentAt < $1.sentAt }
    }

    func sendPrivateMessage(to player: OGSUser, text: String) async throws {
        guard currentUser?.id != nil, currentUser?.id != player.id,
              connectionState == .connected, let socket = webSocketTask else {
            throw OGSError.notConnected
        }
        let message = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty, message.utf8.count <= 500 else {
            throw OGSError.requestRejected("Use between 1 and 500 UTF-8 bytes per message.")
        }
        let ackId = nextAckId
        nextAckId += 1
        let data = try JSONSerialization.data(withJSONObject: ["chat/pm", [
            "player_id": player.id, "username": player.username,
            "uid": UUID().uuidString, "message": message
        ] as [String: Any]])
        let frame = "42\(ackId)" + String(decoding: data, as: UTF8.self)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            ackHandlers[ackId] = { [weak self] result in
                if let line = result as? [String: Any], line["message"] != nil {
                    self?.receivePrivateMessage(line)
                    continuation.resume()
                } else {
                    let detail = (result as? [String: Any])?["error"] as? String
                    continuation.resume(throwing: OGSError.requestRejected(detail ?? "OGS did not confirm the message."))
                }
            }
            Task {
                do {
                    try await socket.send(.string(frame))
                } catch {
                    ackHandlers.removeValue(forKey: ackId)?(["error": error.localizedDescription])
                }
            }
            Task {
                try? await Task.sleep(for: .seconds(8))
                ackHandlers.removeValue(forKey: ackId)?(["error": "OGS did not confirm the message."])
            }
        }
    }

    func addFriend(playerId: Int) async throws {
        guard let user = currentUser, user.id > 0, playerId != user.id else {
            throw OGSError.requestRejected("Sign in to OGS to add another player.")
        }
        try await submitFriendRequest(path: "api/v1/me/friends", body: ["player_id": playerId])
    }

    func respondToFriendInvitation(_ invitation: OGSFriendInvitation, accept: Bool) async throws {
        var body: [String: Any] = ["from_user": invitation.playerId]
        if !accept {
            body["delete"] = true
        }
        try await submitFriendRequest(path: "api/v1/me/friends/invitations", body: body)
        friendInvitations.removeAll { $0.id == invitation.id }
        if let notificationId = invitation.notificationId {
            emit("notification/delete", payload: ["notification_id": notificationId])
        }
    }

    func fetchFriends() async throws -> [OGSUser] {
        let data = try await fetchAccountData(path: "api/v1/ui/friends")
        struct Response: Decodable {
            let friends: [OGSUser]
        }
        return try JSONDecoder().decode(Response.self, from: data).friends.sorted {
            $0.username.localizedCaseInsensitiveCompare($1.username) == .orderedAscending
        }
    }

    func refreshFriendInvitations() async throws {
        guard let accountId = currentUser?.id, accountId > 0 else { return }
        let data = try await fetchAccountData(path: "api/v1/me/friends/invitations/")
        struct Invitation: Decodable {
            let from_user: OGSUser
            let accepted: Bool
        }
        let invitations = try JSONDecoder().decode([Invitation].self, from: data)
        guard currentUser?.id == accountId else { return }
        let notificationIds = Dictionary(uniqueKeysWithValues: friendInvitations.compactMap { invitation in
            invitation.notificationId.map { (invitation.playerId, $0) }
        })
        friendInvitations = invitations.filter { !$0.accepted }.map {
            OGSFriendInvitation(
                playerId: $0.from_user.id,
                username: $0.from_user.username,
                notificationId: notificationIds[$0.from_user.id]
            )
        }
    }


    func fetchAccountData(path: String) async throws -> Data {
        await syncCookiesFromWebKit()
        var request = URLRequest(url: baseURL.appendingPathComponent(path), timeoutInterval: 8)
        applyAuthHeaders(to: &request)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw OGSError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw OGSError.serverError(http.statusCode) }
        return data
    }

    func submitFriendRequest(path: String, body: [String: Any]) async throws {
        await syncCookiesFromWebKit()
        if csrfToken == nil { await refreshUIConfig() }
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        applyAuthHeaders(to: &request)
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OGSError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            if let detail = payload?["error"] as? String ?? payload?["detail"] as? String, !detail.isEmpty {
                throw OGSError.requestRejected(detail)
            }
            throw OGSError.serverError(http.statusCode)
        }
    }

    func blockPlayer(playerId: Int) async throws {
        await syncCookiesFromWebKit()
        var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/me/blocks/"))
        request.httpMethod = "POST"
        applyAuthHeaders(to: &request)
        request.httpBody = try JSONSerialization.data(withJSONObject: ["player_id": playerId])
        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw OGSError.invalidResponse
        }
    }


    func parseGameListResponse(_ data: Data) -> [OGSGameSummary] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]] else {
            return []
        }
        return results.prefix(25).compactMap { item in
            guard let id = item["id"] as? Int else { return nil }
            let name = item["name"] as? String ?? "Game #\(id)"
            let width = item["width"] as? Int ?? 19
            let height = item["height"] as? Int ?? 19
            let players = item["players"] as? [String: Any]
            let black = (players?["black"] as? [String: Any])?["username"] as? String ?? "Black"
            let white = (players?["white"] as? [String: Any])?["username"] as? String ?? "White"
            let outcome = item["outcome"] as? String
            return OGSGameSummary(id: id, name: name, width: width, height: height, blackUsername: black, whiteUsername: white, outcome: outcome)
        }
    }

}
