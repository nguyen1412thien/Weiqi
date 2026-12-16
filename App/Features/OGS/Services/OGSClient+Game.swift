import Foundation
import Observation

extension OGSClient {
    func subscribeToGame(_ game: OGSGameSession) {
        gameSessions[game.id] = game
        game.reload(refreshSubscription: false)
    }

    func unsubscribeFromGame(_ game: OGSGameSession) {
        guard gameSessions.removeValue(forKey: game.id) != nil else { return }
        game.cancelLoading()
        guard !gameSessions.values.contains(where: { $0.gameId == game.gameId }),
              connectedSocketGameIds.remove(game.gameId) != nil else { return }
        if pendingChallengeGameId != game.gameId {
            emit("game/disconnect", payload: ["game_id": game.gameId])
        }
    }

    func announceGame(_ gameId: Int, sourceID: UUID? = nil) {
        activeGameSourceID = sourceID
        activeGameId = gameId
    }

    func handleGameScopedEvent(_ eventName: String, payloadObject: Any?) {
        let parts = eventName.split(separator: "/")
        guard parts.count == 3, parts[0] == "game", let gameId = Int(parts[1]) else { return }
        if gameId == pendingChallengeGameId, eventName.hasSuffix("/gamedata"),
           let payload = payloadObject as? [String: Any],
           let players = payload["players"] as? [String: Any],
           let black = players["black"] as? [String: Any], let blackId = black["id"] as? Int, blackId > 0,
           let white = players["white"] as? [String: Any], let whiteId = white["id"] as? Int, whiteId > 0 {
            openAcceptedChallenge(gameId: gameId)
        }
        for game in gameSessions.values where game.gameId == gameId {
            game.handleEvent(eventName, payloadObject: payloadObject)
        }
    }

    func emitGameConnect(_ gameId: Int) {
        guard connectionState == .connected,
              connectedSocketGameIds.insert(gameId).inserted else { return }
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
}

@Observable
@MainActor
final class OGSGameSession {
    let id = UUID()
    let gameId: Int
    private unowned let client: OGSClient
    var isLoaded = false
    var allowsLiveScoreEstimate = true
    var supportsScoreEstimate = false
    var handicap = 0
    var freeHandicapPlacement = false
    var clockState: OGSClockState?
    private var clockPeriodDuration: TimeInterval?
    private var clockPerMove: TimeInterval?
    var gamePhase: OGSGamePhase = .play {
        didSet {
            if oldValue != .finished, gamePhase == .finished, sawLiveGame, localPlayerColor != nil {
                client.refreshHistoryAfterGame(gameId)
            }
        }
    }
    private var sawLiveGame = false
    var removedStones: Set<BoardPoint> = []
    var pendingUndoMoveNumber: Int?
    var localRequestedUndoMoveNumber: Int?
    var gameOutcome: String?
    var gameWinner: StoneColor?
    var gameIsDraw = false
    var rematchSent: Bool = false
    var blackPlayerName: String?
    var whitePlayerName: String?
    var gameError: String?

    var blackPlayerId: Int?
    var whitePlayerId: Int?
    var bootstrapTask: Task<Void, Never>?
    private var loadTimeout: Task<Void, Never>?
    private var seenGameChatKeys: Set<String> = []
    private var boardUpdateCount = 0

    var onGameData: ((_ snapshot: OGSGameDataSnapshot) -> Void)?
    var onMoveReceived: ((_ col: Int, _ row: Int, _ number: Int?) -> Void)?
    var onMoveRejected: (() -> Void)?
    var onChatReceived: ((_ username: String, _ text: String, _ sentAt: Date?) -> Void)?
    var onUndoAccepted: ((_ moveNumber: Int) -> Void)?

    var localPlayerColor: StoneColor? {
        guard let playerId = client.currentUser?.id, playerId > 0 else { return nil }
        if playerId == blackPlayerId { return .black }
        if playerId == whitePlayerId { return .white }
        return nil
    }

    var opponentId: Int? {
        switch localPlayerColor {
        case .black: whitePlayerId
        case .white: blackPlayerId
        case nil: nil
        }
    }

    init(gameId: Int, client: OGSClient) {
        self.gameId = gameId
        self.client = client
    }

    func cancelLoading() {
        bootstrapTask?.cancel()
        bootstrapTask = nil
        loadTimeout?.cancel()
        loadTimeout = nil
    }

    func reload(refreshSubscription: Bool = true) {
        cancelLoading()
        gameError = nil
        client.ensureConnected()
        bootstrapTask = Task { [weak self] in
            guard let self else { return }
            await self.fetchGameAuthAndBootstrap()
            guard !Task.isCancelled else { return }
            self.bootstrapTask = nil
            // Refresh a subscribed game after undo or retry even if its HTTP snapshot failed.
            if (refreshSubscription || !self.isLoaded),
               self.client.connectedSocketGameIds.remove(self.gameId) != nil {
                self.client.emit("game/disconnect", payload: ["game_id": self.gameId])
            }
            self.client.emitGameConnect(self.gameId)
        }
        loadTimeout = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(10))
            } catch {
                return
            }
            guard let self, !self.isLoaded, self.gameError == nil else { return }
            self.gameError = "OGS did not return game data. The game may be unavailable or still waiting for acceptance."
        }
    }

    private func fetchGameAuthAndBootstrap() async {
        let previousBoardUpdateCount = boardUpdateCount
        await client.syncCookiesFromWebKit()
        var request = URLRequest(url: client.baseURL.appendingPathComponent("api/v1/games/\(gameId)"), timeoutInterval: 6)
        client.applyAuthHeaders(to: &request)
        guard let (data, response) = try? await client.session.data(for: request),
              !Task.isCancelled,
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }
        if let auth = json["auth"] as? String, !auth.isEmpty {
            client.gameAuthByGameId[gameId] = auth
        }
        if boardUpdateCount == previousBoardUpdateCount,
           var gamedata = json["gamedata"] as? [String: Any] {
            for key in ["outcome", "black_lost", "white_lost", "disable_analysis", "handicap"] where gamedata[key] == nil {
                gamedata[key] = json[key]
            }
            applyGameDataPayload(gamedata, fallbackGameId: gameId)
        }
    }

    func sendMove(row: Int, col: Int) {
        guard client.connectionState == .connected else {
            gameError = "Not connected to OGS. Reconnecting…"
            client.ensureConnected()
            return
        }
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        guard col >= 0, col < letters.count, row >= 0, row < letters.count else { return }
        let sgfMove = String([letters[col], letters[row]])
        gameError = nil
        client.emitWithAck("game/move", payload: client.gamePayload(gameId: gameId, extra: ["move": sgfMove])) { [weak self] ack in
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

    func sendPass() {
        guard client.connectionState == .connected else {
            gameError = "Not connected to OGS. Reconnecting…"
            client.ensureConnected()
            return
        }
        client.emitWithAck("game/move", payload: client.gamePayload(gameId: gameId, extra: ["move": ".."])) { [weak self] ack in
            guard let self else { return }
            if let errorStr = ack as? String, !errorStr.isEmpty {
                self.gameError = errorStr
            } else if let dict = ack as? [String: Any], let err = dict["error"] as? String, !err.isEmpty {
                self.gameError = err
            }
        }
    }

    func resignGame() {
        client.emit("game/resign", payload: client.gamePayload(gameId: gameId))
    }

    func sendGameChat(body: String) {
        client.emit("game/chat", payload: client.gamePayload(gameId: gameId, extra: ["body": body, "type": "main"]))
    }

    func requestUndo(moveNumber: Int) {
        localRequestedUndoMoveNumber = moveNumber
        client.emit("game/undo/request", payload: client.gamePayload(gameId: gameId, extra: ["move_number": moveNumber]))
    }

    func acceptUndo(moveNumber: Int) {
        client.emit("game/undo/accept", payload: client.gamePayload(gameId: gameId, extra: ["move_number": moveNumber]))
        pendingUndoMoveNumber = nil
    }

    func setRemovedStones(stones: Set<BoardPoint>, removed: Bool) {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        let coords = stones.compactMap { pt -> String? in
            guard pt.col < letters.count, pt.row < letters.count else { return nil }
            return String([letters[pt.col], letters[pt.row]])
        }.joined()
        client.emit("game/removed_stones/set", payload: client.gamePayload(gameId: gameId, extra: [
            "removed": removed,
            "stones": coords
        ]))
    }

    func acceptRemovedStones() {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        let coords = removedStones.compactMap { pt -> String? in
            guard pt.col < letters.count, pt.row < letters.count else { return nil }
            return String([letters[pt.col], letters[pt.row]])
        }.joined()
        client.emit("game/removed_stones/accept", payload: client.gamePayload(gameId: gameId, extra: ["stones": coords]))
    }


    func applyGameDataPayload(_ payload: [String: Any], fallbackGameId: Int) {
        let gameId = payload["game_id"] as? Int ?? fallbackGameId
        guard gameId == self.gameId else { return }
        boardUpdateCount += 1
        if !isLoaded {
            isLoaded = true
            loadTimeout?.cancel()
            gameError = nil
        }
        if let auth = payload["auth"] as? String, !auth.isEmpty {
            client.gameAuthByGameId[gameId] = auth
        }
        let width = payload["width"] as? Int ?? 19
        let height = payload["height"] as? Int ?? 19
        let rules = (payload["rules"] as? String)?.lowercased()
        if let rules {
            supportsScoreEstimate = width == height && BoardSize(rawValue: width) != nil
                && ["japanese", "chinese", "korean"].contains(rules)
        }
        if let disableAnalysis = payload["disable_analysis"] as? Bool {
            allowsLiveScoreEstimate = !disableAnalysis
        }
        handicap = payload["handicap"] as? Int ?? handicap
        freeHandicapPlacement = payload["free_handicap_placement"] as? Bool ?? (rules == "chinese")
        let initialPlayer: StoneColor = (payload["initial_player"] as? String) == "white" ? .white : .black
        let initialState = payload["initial_state"] as? [String: String] ?? [:]
        var initialStones: [BoardPoint: StoneColor] = [:]
        for color in StoneColor.allCases {
            let coordinates = Array((initialState[color.rawValue] ?? "").utf8)
            for index in stride(from: 0, to: coordinates.count - 1, by: 2) {
                let col = Int(coordinates[index]) - 97
                let row = Int(coordinates[index + 1]) - 97
                if (0..<width).contains(col), (0..<height).contains(row) {
                    initialStones[BoardPoint(row: row, col: col)] = color
                }
            }
        }
        if !initialStones.isEmpty {
            freeHandicapPlacement = false
        }
        let rawMoves = payload["moves"] as? [[Any]] ?? []
        let parsedMoves: [(Int, Int)] = rawMoves.compactMap { entry in
            guard entry.count >= 2, let col = entry[0] as? Int, let row = entry[1] as? Int else { return nil }
            return (col, row)
        }
        if let players = payload["players"] as? [String: Any] {
            let blackDict = players["black"] as? [String: Any]
            let whiteDict = players["white"] as? [String: Any]
            blackPlayerName = blackDict?["username"] as? String
            whitePlayerName = whiteDict?["username"] as? String
            blackPlayerId = blackDict?["id"] as? Int
            whitePlayerId = whiteDict?["id"] as? Int
        }
        if let timeControl = (payload["time_control"] as? [String: Any])
            ?? (payload["time_control_parameters"] as? [String: Any]) {
            clockPeriodDuration = (timeControl["period_time"] as? NSNumber)?.doubleValue
            clockPerMove = (timeControl["per_move"] as? NSNumber)?.doubleValue
        }
        if let clockDict = payload["clock"] as? [String: Any] {
            parseClock(clockDict)
        }
        if let phaseRaw = payload["phase"] as? String, let phase = OGSGamePhase(rawValue: phaseRaw) {
            gamePhase = phase
        }
        applyGameResult(payload)
        if gamePhase != .finished { sawLiveGame = true }
        let snapshot = OGSGameDataSnapshot(
            gameId: gameId,
            width: width,
            height: height,
            initialPlayer: initialPlayer,
            initialStones: initialStones,
            moves: parsedMoves,
            rules: rules,
            komi: payload["komi"] as? Double,
            currentPlayerColor: clockState?.currentColor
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

    func handleEvent(_ eventName: String, payloadObject: Any?) {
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
            applyGameDataPayload(payload, fallbackGameId: gameId)
        } else if eventName.hasSuffix("/move"),
                  let move = payload["move"] as? [Any],
                  move.count >= 2,
                  let col = move[0] as? Int,
                  let row = move[1] as? Int {
            boardUpdateCount += 1
            gameError = nil
            pendingUndoMoveNumber = nil
            localRequestedUndoMoveNumber = nil
            onMoveReceived?(col, row, payload["move_number"] as? Int)
        } else if eventName.hasSuffix("/chat"),
                  let line = payload["line"] as? [String: Any],
                  let username = line["username"] as? String,
                  let body = line["body"] as? String {
            let sentAt = (line["date"] as? NSNumber).flatMap { number -> Date? in
                let seconds = number.doubleValue
                guard seconds.isFinite, seconds > 0 else { return nil }
                return Date(timeIntervalSince1970: seconds)
            }
            let chatKey: String
            if let chatId = line["chat_id"] as? String {
                chatKey = chatId
            } else if let sentAt {
                chatKey = "\(username):\(sentAt.timeIntervalSince1970):\(body)"
            } else {
                chatKey = "\(username):\(body):\(Int(Date().timeIntervalSince1970))"
            }
            guard !seenGameChatKeys.contains(chatKey) else { return }
            seenGameChatKeys.insert(chatKey)
            onChatReceived?(username, body, sentAt)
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
        func number(_ value: Any?) -> Double? {
            (value as? NSNumber)?.doubleValue
        }
        func playerClock(_ value: Any?) -> OGSClockState.Player {
            if let milliseconds = number(value) {
                return .init(mainTime: clockPerMove ?? max(0, milliseconds / 1_000), overtime: nil)
            }
            let data = value as? [String: Any] ?? [:]
            let main = max(0, number(data["thinking_time"]) ?? 0)
            let overtime: OGSClockState.Overtime?
            if let periods = data["periods"] as? Int, periods > 0,
               let duration = clockPeriodDuration ?? number(data["period_time"]), duration > 0 {
                // OGS sends the previous period's remainder in some snapshots.
                // Each turn starts with a full period, then runs from last_move.
                overtime = .byoYomi(periods: periods, periodDuration: duration, timeLeft: duration)
            } else if let moves = data["moves_left"] as? Int, let time = number(data["block_time"]) {
                overtime = .canadian(moves: moves, timeLeft: time)
            } else {
                overtime = nil
            }
            return .init(mainTime: main, overtime: overtime)
        }

        let turnStartedAt = number(payload["last_move"]).flatMap { value in
            value > 0 ? Date(timeIntervalSince1970: value / 1_000) : nil
        }
        let pause = payload["pause"] as? [String: Any]
        var pausedAt = clockState?.pausedAt
        if let isPaused = pause?["paused"] as? Bool {
            if isPaused {
                let timestamp = number(pause?["paused_since"]) ?? number(payload["paused_since"])
                if let timestamp, timestamp > 0 {
                    pausedAt = Date(timeIntervalSince1970: timestamp < 2_000_000_000 ? timestamp : timestamp / 1_000)
                } else if pausedAt == nil {
                    pausedAt = Date().addingTimeInterval(client.serverTimeOffset)
                }
            } else {
                pausedAt = nil
            }
        }
        clockState = OGSClockState(
            black: playerClock(payload["black_time"]),
            white: playerClock(payload["white_time"]),
            currentPlayerId: payload["current_player"] as? Int,
            blackPlayerId: (payload["black_player_id"] as? Int) ?? blackPlayerId,
            whitePlayerId: (payload["white_player_id"] as? Int) ?? whitePlayerId,
            turnStartedAt: turnStartedAt,
            receivedAt: Date(),
            pausedAt: pausedAt,
            startMode: payload["start_mode"] as? Bool == true
        )
    }
}
