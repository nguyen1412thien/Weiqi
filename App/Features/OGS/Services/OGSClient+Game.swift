import Foundation

extension OGSClient {
    // MARK: - Realtime Game Sync, Scoring & Undo

    func connectToGame(_ gameId: Int) {
        gameBootstrapTask?.cancel()
        gameLoadTimeout?.cancel()
        if let subscribedGameId = connectedSocketGameId {
            emit("game/disconnect", payload: ["game_id": subscribedGameId])
            connectedSocketGameId = nil
        }
        matchGameId = gameId
        loadedMatchId = nil
        playerRoleGameId = nil
        gamePhase = .play
        removedStones.removeAll()
        seenGameChatKeys.removeAll()
        pendingUndoMoveNumber = nil
        localRequestedUndoMoveNumber = nil
        gameOutcome = nil
        gameWinner = nil
        gameIsDraw = false
        rematchSent = false
        gameError = nil
        localPlayerColor = nil
        blackPlayerName = nil
        whitePlayerName = nil
        blackPlayerId = nil
        whitePlayerId = nil
        clockState = nil

        gameBootstrapTask = Task { [weak self] in
            guard let self else { return }
            await self.fetchGameAuthAndBootstrap(gameId)
            guard !Task.isCancelled, self.matchGameId == gameId else { return }
            self.emitGameConnect(gameId)
        }
        gameLoadTimeout = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(10))
            } catch {
                return
            }
            guard let self, self.matchGameId == gameId, !self.isGameLoaded(gameId) else { return }
            if self.gameError == nil {
                self.gameError = "OGS did not return game data. The game may be unavailable or still waiting for acceptance."
            }
        }
    }

    func isGameLoaded(_ gameId: Int?) -> Bool {
        gameId != nil && loadedMatchId == gameId
    }

    func hasPlayerRole(in gameId: Int?) -> Bool {
        gameId != nil && gameId == playerRoleGameId && localPlayerColor != nil
    }

    func fetchGameAuthAndBootstrap(_ gameId: Int) async {
        await syncCookiesFromWebKit()
        var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/games/\(gameId)"), timeoutInterval: 6)
        applyAuthHeaders(to: &request)
        guard let (data, response) = try? await session.data(for: request),
              !Task.isCancelled, matchGameId == gameId,
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }
        if let auth = json["auth"] as? String, !auth.isEmpty {
            gameAuthByGameId[gameId] = auth
        }
        if var gamedata = json["gamedata"] as? [String: Any] {
            for key in ["outcome", "black_lost", "white_lost"] where gamedata[key] == nil {
                gamedata[key] = json[key]
            }
            applyGameDataPayload(gamedata, fallbackGameId: gameId)
        }
    }

    func emitGameConnect(_ gameId: Int) {
        guard connectionState == .connected else {
            pendingGameConnectId = gameId
            ensureConnected()
            return
        }
        pendingGameConnectId = nil
        guard connectedSocketGameId != gameId else { return }
        connectedSocketGameId = gameId
        var payload: [String: Any] = ["game_id": gameId, "chat": 1]
        if let userId = currentUser?.id {
            payload["player_id"] = userId
        }
        if let auth = gameAuthByGameId[gameId] {
            payload["auth"] = auth
        }
        emit("game/connect", payload: payload)
    }

    func gamePayload(gameId: Int, extra: [String: Any] = [:]) -> [String: Any] {
        var payload: [String: Any] = ["game_id": gameId]
        if let userId = currentUser?.id {
            payload["player_id"] = userId
        }
        if let auth = gameAuthByGameId[gameId] {
            payload["auth"] = auth
        }
        for (key, value) in extra {
            payload[key] = value
        }
        return payload
    }

    func sendMove(gameId: Int, row: Int, col: Int) {
        guard connectionState == .connected else {
            gameError = "Not connected to OGS. Reconnecting…"
            pendingGameConnectId = gameId
            ensureConnected()
            return
        }
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        guard col >= 0, col < letters.count, row >= 0, row < letters.count else { return }
        let sgfMove = String([letters[col], letters[row]])
        gameError = nil
        emitWithAck("game/move", payload: gamePayload(gameId: gameId, extra: ["move": sgfMove])) { [weak self] ack in
            guard let self else { return }
            if let errorStr = ack as? String, !errorStr.isEmpty {
                self.gameError = self.friendlyGameError(errorStr)
                self.onMoveRejected?()
            } else if let dict = ack as? [String: Any], let err = dict["error"] as? String, !err.isEmpty {
                self.gameError = self.friendlyGameError(err)
                self.onMoveRejected?()
            }
        }
    }

    func sendPass(gameId: Int) {
        guard connectionState == .connected else {
            gameError = "Not connected to OGS. Reconnecting…"
            ensureConnected()
            return
        }
        emitWithAck("game/move", payload: gamePayload(gameId: gameId, extra: ["move": ".."])) { [weak self] ack in
            guard let self else { return }
            if let errorStr = ack as? String, !errorStr.isEmpty {
                self.gameError = errorStr
            } else if let dict = ack as? [String: Any], let err = dict["error"] as? String, !err.isEmpty {
                self.gameError = err
            }
        }
    }

    func resignGame(gameId: Int) {
        emit("game/resign", payload: gamePayload(gameId: gameId))
    }

    func sendGameChat(gameId: Int, body: String) {
        emit("game/chat", payload: gamePayload(gameId: gameId, extra: ["body": body, "type": "main"]))
    }

    func requestUndo(gameId: Int, moveNumber: Int) {
        localRequestedUndoMoveNumber = moveNumber
        emit("game/undo/request", payload: gamePayload(gameId: gameId, extra: ["move_number": moveNumber]))
    }

    func acceptUndo(gameId: Int, moveNumber: Int) {
        emit("game/undo/accept", payload: gamePayload(gameId: gameId, extra: ["move_number": moveNumber]))
        pendingUndoMoveNumber = nil
    }

    func setRemovedStones(gameId: Int, stones: Set<BoardPoint>, removed: Bool) {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        let coords = stones.compactMap { pt -> String? in
            guard pt.col < letters.count, pt.row < letters.count else { return nil }
            return String([letters[pt.col], letters[pt.row]])
        }.joined()
        emit("game/removed_stones/set", payload: gamePayload(gameId: gameId, extra: [
            "removed": removed,
            "stones": coords
        ]))
    }

    func acceptRemovedStones(gameId: Int) {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        let coords = removedStones.compactMap { pt -> String? in
            guard pt.col < letters.count, pt.row < letters.count else { return nil }
            return String([letters[pt.col], letters[pt.row]])
        }.joined()
        emit("game/removed_stones/accept", payload: gamePayload(gameId: gameId, extra: ["stones": coords]))
    }


    func applyGameDataPayload(_ payload: [String: Any], fallbackGameId: Int) {
        let gameId = payload["game_id"] as? Int ?? fallbackGameId
        guard gameId == matchGameId else { return }
        if !isGameLoaded(gameId) {
            loadedMatchId = gameId
            gameLoadTimeout?.cancel()
            gameError = nil
        }
        if let auth = payload["auth"] as? String, !auth.isEmpty {
            gameAuthByGameId[gameId] = auth
        }
        let width = payload["width"] as? Int ?? 19
        let height = payload["height"] as? Int ?? 19
        let initialPlayer: StoneColor = (payload["initial_player"] as? String) == "white" ? .white : .black
        let rawMoves = payload["moves"] as? [[Any]] ?? []
        let parsedMoves: [(Int, Int)] = rawMoves.compactMap { entry in
            guard entry.count >= 2, let col = entry[0] as? Int, let row = entry[1] as? Int else { return nil }
            return (col, row)
        }
        if let players = payload["players"] as? [String: Any] {
            playerRoleGameId = gameId
            let blackDict = players["black"] as? [String: Any]
            let whiteDict = players["white"] as? [String: Any]
            blackPlayerName = blackDict?["username"] as? String
            whitePlayerName = whiteDict?["username"] as? String
            blackPlayerId = blackDict?["id"] as? Int
            whitePlayerId = whiteDict?["id"] as? Int
            if let myId = currentUser?.id {
                if blackPlayerId == myId {
                    localPlayerColor = .black
                } else if whitePlayerId == myId {
                    localPlayerColor = .white
                } else {
                    localPlayerColor = nil
                }
            }
        }
        if let clockDict = payload["clock"] as? [String: Any] {
            parseClock(clockDict)
        }
        if let phaseRaw = payload["phase"] as? String, let phase = OGSGamePhase(rawValue: phaseRaw) {
            gamePhase = phase
        }
        applyGameResult(payload)
        let currentColor: StoneColor?
        if let currentId = clockState?.currentPlayerId {
            if currentId == blackPlayerId {
                currentColor = .black
            } else if currentId == whitePlayerId {
                currentColor = .white
            } else {
                currentColor = nil
            }
        } else {
            currentColor = nil
        }
        let snapshot = OGSGameDataSnapshot(
            gameId: gameId,
            width: width,
            height: height,
            initialPlayer: initialPlayer,
            moves: parsedMoves,
            rules: payload["rules"] as? String,
            komi: payload["komi"] as? Double,
            currentPlayerColor: currentColor
        )
        onGameData?(snapshot)
    }

    func applyGameResult(_ payload: [String: Any]) {
        if let outcome = payload["outcome"] as? String, !outcome.isEmpty {
            gameOutcome = outcome
            gamePhase = .finished
        }
        guard gamePhase == .finished else { return }
        let winner = payload["winner"]
        if let winnerId = winner as? Int, winnerId > 0, winnerId == blackPlayerId {
            gameWinner = .black
        } else if let winnerId = winner as? Int, winnerId > 0, winnerId == whitePlayerId {
            gameWinner = .white
        } else if let color = winner as? String, let resolved = StoneColor(rawValue: color.lowercased()) {
            gameWinner = resolved
        } else if let blackLost = payload["black_lost"] as? Bool,
                  let whiteLost = payload["white_lost"] as? Bool,
                  blackLost != whiteLost {
            gameWinner = blackLost ? .white : .black
        }
        gameIsDraw = gameWinner == nil && ["draw", "tie", "jigo", "0"].contains(gameOutcome?.lowercased() ?? "")
    }

    func handleGameScopedEvent(_ eventName: String, payloadObject: Any?) {
        let gameId = eventName.split(separator: "/").dropFirst().first.flatMap { Int($0) }
        if let gameId, gameId == pendingChallengeGameId, eventName.hasSuffix("/gamedata"),
           let payload = payloadObject as? [String: Any],
           let players = payload["players"] as? [String: Any],
           let black = players["black"] as? [String: Any], let blackId = black["id"] as? Int, blackId > 0,
           let white = players["white"] as? [String: Any], let whiteId = white["id"] as? Int, whiteId > 0 {
            openAcceptedChallenge(gameId: gameId)
            return
        }
        guard gameId != nil, gameId == matchGameId else { return }
        if eventName.hasSuffix("/error"), let message = payloadObject as? String {
            gameError = friendlyGameError(message)
            onMoveRejected?()
            return
        }
        if eventName.hasSuffix("/phase"), let phase = payloadObject as? String, let next = OGSGamePhase(rawValue: phase) {
            gamePhase = next
            return
        }
        guard let payload = payloadObject as? [String: Any] else { return }

        if eventName.hasSuffix("/gamedata") {
            if let gameId { applyGameDataPayload(payload, fallbackGameId: gameId) }
        } else if eventName.hasSuffix("/move"),
                  let move = payload["move"] as? [Any],
                  move.count >= 2,
                  let col = move[0] as? Int,
                  let row = move[1] as? Int {
            gameError = nil
            pendingUndoMoveNumber = nil
            localRequestedUndoMoveNumber = nil
            onMoveReceived?(col, row, payload["move_number"] as? Int)
        } else if eventName.hasSuffix("/chat"),
                  let line = payload["line"] as? [String: Any],
                  let username = line["username"] as? String,
                  let body = line["body"] as? String {
            let chatKey: String
            if let chatId = line["chat_id"] as? String {
                chatKey = chatId
            } else if let date = line["date"] as? Int {
                chatKey = "\(username):\(date):\(body)"
            } else {
                chatKey = "\(username):\(body):\(Int(Date().timeIntervalSince1970))"
            }
            guard !seenGameChatKeys.contains(chatKey) else { return }
            seenGameChatKeys.insert(chatKey)
            onChatReceived?(username, body)
        } else if eventName.hasSuffix("/clock") {
            parseClock(payload)
        } else if eventName.hasSuffix("/removed_stones_accepted"),
                  payload["phase"] as? String == "finished" {
            gamePhase = .finished
            applyGameResult(payload)
        } else if eventName.hasSuffix("/phase"),
                  let phaseRaw = payload["phase"] as? String,
                  let phase = OGSGamePhase(rawValue: phaseRaw) {
            gamePhase = phase
        } else if eventName.hasSuffix("/undo_requested"),
                  let moveNumber = payload["move_number"] as? Int {
            pendingUndoMoveNumber = moveNumber
        } else if eventName.hasSuffix("/undo_accepted"),
                  let moveNumber = payload["move_number"] as? Int {
            pendingUndoMoveNumber = nil
            localRequestedUndoMoveNumber = nil
            onUndoAccepted?(moveNumber)
        } else if eventName.hasSuffix("/removed_stones"),
                  let removed = payload["removed"] as? Bool,
                  let stonesStr = payload["stones"] as? String {
            let letters = Array("abcdefghijklmnopqrstuvwxyz")
            let chars = Array(stonesStr)
            var idx = 0
            while idx + 1 < chars.count {
                if let col = letters.firstIndex(of: chars[idx]),
                   let row = letters.firstIndex(of: chars[idx + 1]) {
                    let pt = BoardPoint(row: row, col: col)
                    if removed {
                        removedStones.insert(pt)
                    } else {
                        removedStones.remove(pt)
                    }
                }
                idx += 2
            }
        }
    }

    func friendlyGameError(_ raw: String) -> String {
        let lower = raw.lowercased()
        if lower.contains("illegal_self_capture") || lower.contains("suicide") {
            return "Illegal move: self-capture (suicide) is not allowed."
        }
        if lower.contains("illegal_ko") || lower.contains("ko violation") {
            return "Illegal move: Ko rule violation."
        }
        if lower.contains("not your turn") {
            return "Not your turn."
        }
        return raw
    }

    func parseClock(_ payload: [String: Any]) {
        func extractTime(_ value: Any?) -> (Double, Int?, Int?) {
            if let seconds = value as? Double {
                return (seconds, nil, nil)
            }
            if let dict = value as? [String: Any] {
                let thinking = dict["thinking_time"] as? Double ?? 0
                let periods = dict["periods"] as? Int
                let periodTime = dict["period_time"] as? Int
                let periodLeft = dict["period_time_left"] as? Double
                let effective = thinking > 0 ? thinking : (periodLeft ?? Double(periodTime ?? 0))
                return (effective, periods, periodTime)
            }
            return (0, nil, nil)
        }
        let (blackTime, blackPeriods, blackPeriodTime) = extractTime(payload["black_time"])
        let (whiteTime, whitePeriods, whitePeriodTime) = extractTime(payload["white_time"])
        let currentId = payload["current_player"] as? Int
        let bId = payload["black_player_id"] as? Int ?? blackPlayerId
        let wId = payload["white_player_id"] as? Int ?? whitePlayerId
        clockState = OGSClockState(
            blackTimeLeft: blackTime,
            whiteTimeLeft: whiteTime,
            blackPeriodsLeft: blackPeriods,
            whitePeriodsLeft: whitePeriods,
            blackPeriodTime: blackPeriodTime,
            whitePeriodTime: whitePeriodTime,
            blackPlayerId: bId,
            whitePlayerId: wId,
            currentPlayerId: currentId,
            lastUpdate: Date()
        )
    }

}
