import Foundation
import Observation

@Observable
@MainActor
final class MatchSessionStore {
    struct StonePlacement: Equatable {
        let id = UUID()
        let point: BoardPoint
        let startedAt = ContinuousClock.now
    }

    var configuration: MatchConfiguration = MatchConfiguration()
    var stones: [BoardPoint: StoneColor] = [:]
    var currentTurn: StoneColor = .black
    var moves: [MoveRecord] = []
    var blackCaptures: Int = 0
    var whiteCaptures: Int = 0
    var showsCoordinates: Bool = true
    var showsLastMoveMarker: Bool = true
    var showsInspector: Bool = true
    var selectedInspectorTab: InspectorTab = .match
    var chatMessages: [ChatMessage] = []
    var hasUnreadChat: Bool = false
    var boardMaterial: BoardMaterial = .kaya
    var isShowingNewMatchSheet: Bool = false
    var showsScoreEstimate = false
    var scoreEstimate: (position: ScoreEstimatePosition, result: ScoreEstimate)?
    var scoreAnalysisEngine: KataGoEngine?
    var isShowingResignConfirmation: Bool = false
    var statusMessage: String? = nil
    var isAIThinking: Bool = false
    var viewingMoveIndex: Int? = nil
    var stonePlacement: StonePlacement?
    var coachHintPoint: BoardPoint?
    var coachHintRequestID: UUID?
    let ogsClient = OGSClient.shared
    var aiEngine: KataGoEngine?
    var aiTask: Task<Void, Never>?
    var startedAIConfigId: UUID?
    private(set) var ogsGame: OGSGameSession?
    private var pendingOptimisticMove: (
        previousStones: [BoardPoint: StoneColor],
        previousTurn: StoneColor,
        previousBlackCaptures: Int,
        previousWhiteCaptures: Int
    )?
    private var lastOGSSnapshotGameId: Int?
    private(set) var initialStones: [BoardPoint: StoneColor] = [:]
    private(set) var initialPlayer: StoneColor = .black

    init(configuration: MatchConfiguration = MatchConfiguration()) {
        self.configuration = configuration
    }

    func connectToOGSIfNeeded() {
        guard configuration.gameMode == .onlineOGS,
              let gameId = configuration.ogsGameId,
              ogsGame?.gameId != gameId else { return }
        disconnectFromOGS()
        let game = OGSGameSession(gameId: gameId, client: ogsClient)
        ogsGame = game
        setupOGSHandlers(game)
        ogsClient.subscribeToGame(game)
    }

    func disconnectFromOGS() {
        guard let ogsGame else { return }
        ogsClient.unsubscribeFromGame(ogsGame)
        self.ogsGame = nil
    }

    var hasLoadedOGSGame: Bool {
        ogsGame?.isLoaded == true
    }

    func retryLoadingOGSGame() {
        statusMessage = nil
        ogsGame?.reload()
    }

    var isMatchFinished: Bool {
        if configuration.gameMode == .onlineOGS {
            return ogsGame?.gamePhase == .finished || statusMessage == "Resigned match."
        }
        return statusMessage?.contains("wins.") == true
    }

    var canLocalPlayerMove: Bool {
        guard !isReviewingHistory else { return false }
        if configuration.gameMode == .ai {
            return !isAIThinking && !isMatchFinished && currentTurn == configuration.playerColor
        }
        guard configuration.gameMode == .onlineOGS else { return true }
        guard ogsGame?.gamePhase == .play else { return false }
        if let myColor = ogsGame?.localPlayerColor {
            return myColor == currentTurn
        }
        return false
    }

    var isSpectatingOGS: Bool {
        configuration.gameMode == .onlineOGS
            && ogsGame?.localPlayerColor == nil
            && ogsGame?.blackPlayerName != nil
    }

    var showsPlayerControls: Bool {
        configuration.gameMode != .onlineOGS || ogsGame?.localPlayerColor != nil
    }

    var isReviewingHistory: Bool {
        if let idx = viewingMoveIndex {
            return idx < moves.count
        }
        return false
    }

    var effectiveViewingMoveNumber: Int {
        viewingMoveIndex ?? moves.count
    }

    var displayedStones: [BoardPoint: StoneColor] {
        isReviewingHistory ? replayedBoard.stones : stones
    }

    var replayedBoard: (stones: [BoardPoint: StoneColor], blackCaptures: Int, whiteCaptures: Int) {
        var board = initialStones
        var black = 0
        var white = 0
        for move in moves.prefix(effectiveViewingMoveNumber) {
            guard let pt = move.point else { continue }
            board[pt] = move.color
            let captured = removeCapturedOpponentGroups(in: &board, around: pt, opponent: move.color.opposite)
            if move.color == .black {
                black += captured
            } else {
                white += captured
            }
        }
        return (board, black, white)
    }

    var displayedLastMovePoint: BoardPoint? {
        guard let targetCount = viewingMoveIndex, targetCount < moves.count else {
            return moves.last?.point
        }
        guard targetCount > 0 else { return nil }
        return moves[targetCount - 1].point
    }

    func viewMove(at index: Int) {
        let clamped = max(0, min(index, moves.count))
        guard clamped != effectiveViewingMoveNumber else { return }
        clearCoachHint()
        viewingMoveIndex = (clamped == moves.count) ? nil : clamped
        stonePlacement = displayedLastMovePoint.map { StonePlacement(point: $0) }
    }

    func stepReplayBackward() {
        viewMove(at: effectiveViewingMoveNumber - 1)
    }

    func stepReplayForward() {
        viewMove(at: effectiveViewingMoveNumber + 1)
    }

    func jumpToStart() {
        viewMove(at: 0)
    }

    func jumpToLatest() {
        viewMove(at: moves.count)
    }

    private func setupOGSHandlers(_ game: OGSGameSession) {
        let gameId = game.gameId
        game.onGameData = { [weak self] snapshot in
            guard let self, snapshot.gameId == gameId else { return }
            let previousMoveCount = self.moves.count
            let continuesLiveGame = self.lastOGSSnapshotGameId == gameId
                && !self.isReviewingHistory
                && (previousMoveCount...previousMoveCount + 1).contains(snapshot.moves.count)
                && zip(self.moves, snapshot.moves).allSatisfy { move, coordinates in
                    let (col, row) = coordinates
                    return move.point == (col >= 0 && row >= 0 ? BoardPoint(row: row, col: col) : nil)
                }
            self.lastOGSSnapshotGameId = gameId
            if let size = BoardSize(rawValue: snapshot.width) {
                self.configuration.boardSize = size
            }
            if let rules = snapshot.rules {
                self.configuration.ruleset = rules == "chinese" ? .chinese : .japanese
            }
            if let komi = snapshot.komi {
                self.configuration.komi = komi
            }
            self.clearCoachHint()
            self.initialStones = snapshot.initialStones
            self.initialPlayer = snapshot.initialPlayer
            self.stones = snapshot.initialStones
            self.moves.removeAll()
            self.viewingMoveIndex = nil
            if !continuesLiveGame { self.stonePlacement = nil }
            self.blackCaptures = 0
            self.whiteCaptures = 0
            self.currentTurn = snapshot.initialPlayer
            for (col, row) in snapshot.moves {
                self.applyMoveLocally(col: col, row: row)
            }
            if let serverTurn = snapshot.currentPlayerColor {
                self.currentTurn = serverTurn
            }
            if continuesLiveGame && snapshot.moves.count > previousMoveCount {
                self.stonePlacement = self.displayedLastMovePoint.map { StonePlacement(point: $0) }
            }
        }

        game.onMoveReceived = { [weak self] col, row, moveNumber in
            guard let self else { return }
            self.pendingOptimisticMove = nil
            if let moveNumber, moveNumber <= self.moves.count {
                return
            }
            if col >= 0 && row >= 0,
               let last = self.moves.last,
               last.point == BoardPoint(row: row, col: col) {
                return
            }
            self.viewingMoveIndex = nil
            let captured = self.applyMoveLocally(col: col, row: row)
            self.stonePlacement = self.displayedLastMovePoint.map { StonePlacement(point: $0) }
            if col >= 0 && row >= 0 {
                SoundManager.shared.playStone()
                if captured > 0 {
                    SoundManager.shared.playCapture(count: captured)
                }
            } else {
                SoundManager.shared.playPass()
            }
        }

        game.onMoveRejected = { [weak self, weak game] in
            guard let self, let game, self.ogsGame === game,
                  let pending = self.pendingOptimisticMove else { return }
            self.pendingOptimisticMove = nil
            self.stones = pending.previousStones
            self.currentTurn = pending.previousTurn
            self.blackCaptures = pending.previousBlackCaptures
            self.whiteCaptures = pending.previousWhiteCaptures
            if !self.moves.isEmpty {
                self.moves.removeLast()
            }
            self.stonePlacement = nil
        }

        game.onUndoAccepted = { [weak game] _ in
            game?.reload()
        }

        game.onChatReceived = { [weak self] username, text, sentAt in
            guard let self else { return }
            let sender: StoneColor
            if let blackName = self.ogsGame?.blackPlayerName, username == blackName {
                sender = .black
            } else if let whiteName = self.ogsGame?.whitePlayerName, username == whiteName {
                sender = .white
            } else {
                sender = (username == self.ogsClient.currentUser?.username) ? .black : .white
            }
            self.chatMessages.append(ChatMessage(sender: sender, senderName: username, text: text, timestamp: sentAt))
            if self.selectedInspectorTab != .chat {
                self.hasUnreadChat = true
            }
        }
    }

    @discardableResult
    func applyMoveLocally(col: Int, row: Int) -> Int {
        clearCoachHint()
        if col >= 0 && row >= 0 {
            let pt = BoardPoint(row: row, col: col)
            let mover = currentTurn
            stones[pt] = mover
            let captured = removeCapturedOpponentGroups(in: &stones, around: pt, opponent: mover.opposite)
            if mover == .black {
                blackCaptures += captured
            } else {
                whiteCaptures += captured
            }
            moves.append(MoveRecord(number: moves.count + 1, color: mover, point: pt))
            currentTurn = nextPlayer(after: mover, moveNumber: moves.count)
            return captured
        } else {
            moves.append(MoveRecord(number: moves.count + 1, color: currentTurn, point: nil))
            currentTurn = currentTurn.opposite
            return 0
        }
    }

    func nextPlayer(after mover: StoneColor, moveNumber: Int) -> StoneColor {
        if let game = ogsGame, game.freeHandicapPlacement, moveNumber < game.handicap {
            return mover
        }
        return mover.opposite
    }

    private func removeCapturedOpponentGroups(in board: inout [BoardPoint: StoneColor], around point: BoardPoint, opponent: StoneColor) -> Int {
        let size = configuration.boardSize.rawValue
        let directions = [(-1, 0), (1, 0), (0, -1), (0, 1)]
        var visited = Set<BoardPoint>()
        var totalCaptured = 0

        for (dr, dc) in directions {
            let neighbor = BoardPoint(row: point.row + dr, col: point.col + dc)
            guard neighbor.row >= 0, neighbor.row < size,
                  neighbor.col >= 0, neighbor.col < size,
                  board[neighbor] == opponent,
                  !visited.contains(neighbor) else {
                continue
            }

            var group: [BoardPoint] = []
            var queue: [BoardPoint] = [neighbor]
            var hasLiberty = false
            visited.insert(neighbor)

            while let current = queue.popLast() {
                group.append(current)
                for (nr, nc) in directions {
                    let next = BoardPoint(row: current.row + nr, col: current.col + nc)
                    guard next.row >= 0, next.row < size, next.col >= 0, next.col < size else { continue }
                    if let color = board[next] {
                        if color == opponent && !visited.contains(next) {
                            visited.insert(next)
                            queue.append(next)
                        }
                    } else {
                        hasLiberty = true
                    }
                }
            }

            if !hasLiberty {
                for dead in group {
                    board.removeValue(forKey: dead)
                }
                totalCaptured += group.count
            }
        }
        return totalCaptured
    }

    private func isSelfCapture(at point: BoardPoint, color: StoneColor) -> Bool {
        let size = configuration.boardSize.rawValue
        var simulated = stones
        simulated[point] = color
        let captured = removeCapturedOpponentGroups(in: &simulated, around: point, opponent: color.opposite)
        if captured > 0 { return false }

        let directions = [(-1, 0), (1, 0), (0, -1), (0, 1)]
        var visited: Set<BoardPoint> = [point]
        var queue: [BoardPoint] = [point]
        while let current = queue.popLast() {
            for (dr, dc) in directions {
                let next = BoardPoint(row: current.row + dr, col: current.col + dc)
                guard next.row >= 0, next.row < size, next.col >= 0, next.col < size else { continue }
                if let neighborColor = simulated[next] {
                    if neighborColor == color && !visited.contains(next) {
                        visited.insert(next)
                        queue.append(next)
                    }
                } else {
                    return false
                }
            }
        }
        return true
    }

    var canUndo: Bool {
        !moves.isEmpty
    }

    var windowSubtitle: String {
        "\(configuration.boardSize.label) · \(configuration.gameMode.rawValue) · \(configuration.ruleset.rawValue) · Move \(moves.count)"
    }

    func startNewMatch(with config: MatchConfiguration) {
        stopAI()
        disconnectFromOGS()
        configuration = config
        stopScoreEstimate()
        clearCoachHint()
        pendingOptimisticMove = nil
        lastOGSSnapshotGameId = nil
        initialStones.removeAll()
        initialPlayer = .black
        stones.removeAll()
        moves.removeAll()
        currentTurn = .black
        blackCaptures = 0
        whiteCaptures = 0
        chatMessages.removeAll()
        hasUnreadChat = false
        viewingMoveIndex = nil
        stonePlacement = nil
        statusMessage = nil
        isShowingNewMatchSheet = false
        connectToOGSIfNeeded()
        if config.gameMode == .ai {
            startAIIfNeeded()
        }
    }

    func changeBoardSize(_ size: BoardSize) {
        var next = configuration
        next.boardSize = size
        startNewMatch(with: next)
    }

    func placeStone(at point: BoardPoint) {
        if isReviewingHistory {
            jumpToLatest()
            return
        }
        let size = configuration.boardSize.rawValue
        guard point.row >= 0, point.row < size,
              point.col >= 0, point.col < size else {
            return
        }

        if configuration.gameMode == .onlineOGS {
            guard let game = ogsGame else { return }
            guard game.isLoaded, let myColor = game.localPlayerColor else { return }
            if game.gamePhase == .stoneRemoval {
                guard stones[point] != nil else { return }
                let isCurrentlyRemoved = game.removedStones.contains(point)
                game.setRemovedStones(stones: [point], removed: !isCurrentlyRemoved)
                return
            }
            guard game.gamePhase == .play, stones[point] == nil else { return }
            guard ogsClient.connectionState == .connected else {
                statusMessage = "Connecting to OGS…"
                ogsClient.ensureConnected()
                return
            }
            guard myColor == currentTurn else {
                statusMessage = "Not your turn (you are \(myColor.displayName))."
                return
            }
            if isSelfCapture(at: point, color: currentTurn) {
                statusMessage = "Illegal move: self-capture (suicide) is not allowed."
                return
            }
            pendingOptimisticMove = (
                previousStones: stones,
                previousTurn: currentTurn,
                previousBlackCaptures: blackCaptures,
                previousWhiteCaptures: whiteCaptures
            )
            let captured = applyMoveLocally(col: point.col, row: point.row)
            stonePlacement = StonePlacement(point: point)
            SoundManager.shared.playStone()
            if captured > 0 {
                SoundManager.shared.playCapture(count: captured)
            }
            game.sendMove(row: point.row, col: point.col)
            statusMessage = nil
            return
        }

        if configuration.gameMode == .ai {
            guard !isAIThinking, !isMatchFinished, currentTurn == configuration.playerColor else { return }
            guard stones[point] == nil else { return }
            if isSelfCapture(at: point, color: currentTurn) {
                statusMessage = "Illegal move: self-capture (suicide) is not allowed."
                return
            }
            let mover = currentTurn
            let captured = applyMoveLocally(col: point.col, row: point.row)
            stonePlacement = StonePlacement(point: point)
            statusMessage = nil
            SoundManager.shared.playStone()
            if captured > 0 {
                SoundManager.shared.playCapture(count: captured)
            }
            let boardSize = configuration.boardSize.rawValue
            aiTask = Task { [weak self] in
                guard let self, let engine = self.aiEngine else { return }
                do {
                    try await engine.play(color: mover, point: point, boardSize: boardSize)
                    await self.requestAIMove()
                } catch {
                    guard !Task.isCancelled else { return }
                    self.isAIThinking = false
                    self.statusMessage = error.localizedDescription
                }
            }
            return
        }

        guard stones[point] == nil else { return }
        if isSelfCapture(at: point, color: currentTurn) {
            statusMessage = "Illegal move: self-capture (suicide) is not allowed."
            return
        }
        let captured = applyMoveLocally(col: point.col, row: point.row)
        stonePlacement = StonePlacement(point: point)
        statusMessage = nil
        SoundManager.shared.playStone()
        if captured > 0 {
            SoundManager.shared.playCapture(count: captured)
        }
    }

    func passTurn() {
        viewingMoveIndex = nil
        stonePlacement = nil
        if configuration.gameMode == .onlineOGS {
            guard let game = ogsGame else { return }
            guard let myColor = game.localPlayerColor, game.gamePhase == .play else { return }
            if myColor != currentTurn {
                statusMessage = "Not your turn to pass."
                return
            }
            game.sendPass()
            statusMessage = nil
            return
        }

        if configuration.gameMode == .ai {
            guard !isAIThinking, !isMatchFinished, currentTurn == configuration.playerColor else { return }
            let mover = currentTurn
            _ = applyMoveLocally(col: -1, row: -1)
            SoundManager.shared.playPass()
            if moves.count >= 2, moves.suffix(2).allSatisfy({ $0.point == nil }) {
                statusMessage = "Both players passed — ready to score."
                return
            }
            let boardSize = configuration.boardSize.rawValue
            aiTask = Task { [weak self] in
                guard let self, let engine = self.aiEngine else { return }
                do {
                    try await engine.play(color: mover, point: nil, boardSize: boardSize)
                    await self.requestAIMove()
                } catch {
                    guard !Task.isCancelled else { return }
                    self.isAIThinking = false
                    self.statusMessage = error.localizedDescription
                }
            }
            return
        }

        moves.append(MoveRecord(number: moves.count + 1, color: currentTurn, point: nil))
        currentTurn = currentTurn.opposite
        SoundManager.shared.playPass()

        if moves.count >= 2 {
            let lastTwo = moves.suffix(2)
            if lastTwo.allSatisfy({ $0.point == nil }) {
                statusMessage = "Both players passed — ready to score."
                return
            }
        }
        statusMessage = nil
    }

    func undoLastMove() {
        viewingMoveIndex = nil
        stonePlacement = nil
        clearCoachHint()
        if configuration.gameMode == .onlineOGS {
            guard let game = ogsGame else { return }
            game.requestUndo(moveNumber: moves.count)
            statusMessage = "Undo request sent to opponent."
            return
        }
        if configuration.gameMode == .ai {
            aiTask?.cancel()
            aiTask = nil
            isAIThinking = false
            let undoCount = (currentTurn == configuration.playerColor && moves.count >= 2) ? 2 : 1
            let actualCount = min(undoCount, moves.count)
            guard actualCount > 0 else { return }
            moves.removeLast(actualCount)
            rebuildBoardFromMoves()
            statusMessage = nil
            if let engine = aiEngine {
                let history = moves
                let boardSize = configuration.boardSize.rawValue
                isAIThinking = true
                aiTask = Task { [weak self] in
                    do {
                        try await engine.syncBoard(moves: history, boardSize: boardSize)
                        guard let self, !Task.isCancelled else { return }
                        if self.currentTurn != self.configuration.playerColor {
                            await self.requestAIMove()
                        } else {
                            self.isAIThinking = false
                        }
                    } catch {
                        guard let self, !Task.isCancelled else { return }
                        self.isAIThinking = false
                        self.statusMessage = error.localizedDescription
                    }
                }
            }
            return
        }
        guard !moves.isEmpty else { return }
        moves.removeLast()
        rebuildBoardFromMoves()
        statusMessage = nil
    }

    private func rebuildBoardFromMoves() {
        let history = moves
        stones.removeAll()
        moves.removeAll()
        blackCaptures = 0
        whiteCaptures = 0
        currentTurn = .black
        for record in history {
            if let pt = record.point {
                _ = applyMoveLocally(col: pt.col, row: pt.row)
            } else {
                _ = applyMoveLocally(col: -1, row: -1)
            }
        }
    }

    func acceptOGSUndo() {
        guard let game = ogsGame, let moveNumber = game.pendingUndoMoveNumber else { return }
        game.acceptUndo(moveNumber: moveNumber)
    }

    func acceptOGSScore() {
        guard let game = ogsGame, game.localPlayerColor != nil else { return }
        game.acceptRemovedStones()
        statusMessage = "Score accepted."
    }

    func requestRematch() {
        guard showsPlayerControls else { return }
        if configuration.gameMode == .onlineOGS {
            guard let game = ogsGame else { return }
            Task {
                await ogsClient.requestRematch(
                    in: game,
                    boardSize: configuration.boardSize,
                    ruleset: configuration.ruleset,
                    komi: configuration.komi
                )
            }
        } else {
            var next = configuration
            next.id = UUID()
            startNewMatch(with: next)
        }
    }

    func acceptIncomingOGSChallenge() {
        Task {
            await ogsClient.acceptIncomingChallenge(in: ogsGame)
        }
    }

    func switchToOGSGame(_ newGameId: Int) {
        var next = configuration
        next.ogsGameId = newGameId
        startNewMatch(with: next)
    }

    func resignCurrentPlayer() {
        clearCoachHint()
        if configuration.gameMode == .onlineOGS {
            guard let game = ogsGame else { return }
            game.resignGame()
            statusMessage = "Resigned match."
            return
        }
        statusMessage = "\(currentTurn.displayName) resigned. \(currentTurn.opposite.displayName) wins."
    }

    func selectInspectorTab(_ tab: InspectorTab) {
        selectedInspectorTab = tab
        if tab == .chat {
            hasUnreadChat = false
        }
    }

    func sendChatMessage(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if configuration.gameMode == .onlineOGS {
            guard let game = ogsGame else { return }
            game.sendGameChat(body: trimmed)
            return
        }
        chatMessages.append(ChatMessage(sender: currentTurn, text: trimmed))
        if selectedInspectorTab != .chat {
            hasUnreadChat = true
        }
    }
}
