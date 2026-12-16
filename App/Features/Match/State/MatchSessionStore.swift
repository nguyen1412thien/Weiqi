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
    var isShowingScorePlaceholderAlert: Bool = false
    var isShowingResignConfirmation: Bool = false
    var statusMessage: String? = nil
    var isAIThinking: Bool = false
    var viewingMoveIndex: Int? = nil
    var stonePlacement: StonePlacement?
    var coachHintPoint: BoardPoint?
    let ogsClient = OGSClient.shared
    var aiEngine: KataGoEngine?
    var aiTask: Task<Void, Never>?
    var startedAIConfigId: UUID?
    private var connectedOGSGameId: Int?
    private var pendingOptimisticMove: (
        previousStones: [BoardPoint: StoneColor],
        previousTurn: StoneColor,
        previousBlackCaptures: Int,
        previousWhiteCaptures: Int
    )?
    private var lastOGSSnapshotGameId: Int?

    init(configuration: MatchConfiguration = MatchConfiguration()) {
        self.configuration = configuration
    }

    func connectToOGSIfNeeded() {
        guard configuration.gameMode == .onlineOGS,
              let gameId = activeOGSGameId,
              connectedOGSGameId != gameId else {
            return
        }
        connectedOGSGameId = gameId
        setupOGSHandlers(gameId: gameId)
    }

    private var activeOGSGameId: Int? {
        configuration.ogsGameId ?? ogsClient.activeGameId
    }

    var hasLoadedOGSGame: Bool {
        ogsClient.isGameLoaded(activeOGSGameId)
    }

    func retryLoadingOGSGame() {
        guard configuration.gameMode == .onlineOGS, let gameId = activeOGSGameId else { return }
        statusMessage = nil
        setupOGSHandlers(gameId: gameId)
    }

    var isMatchFinished: Bool {
        if configuration.gameMode == .onlineOGS {
            return ogsClient.gamePhase == .finished || statusMessage == "Resigned match."
        }
        return statusMessage?.contains("wins.") == true
    }

    var canLocalPlayerMove: Bool {
        guard !isReviewingHistory else { return false }
        if configuration.gameMode == .ai {
            return !isAIThinking && !isMatchFinished && currentTurn == configuration.playerColor
        }
        guard configuration.gameMode == .onlineOGS else { return true }
        guard ogsClient.gamePhase == .play else { return false }
        if let myColor = ogsClient.localPlayerColor {
            return myColor == currentTurn
        }
        return false
    }

    var isSpectatingOGS: Bool {
        configuration.gameMode == .onlineOGS
            && ogsClient.localPlayerColor == nil
            && ogsClient.blackPlayerName != nil
    }

    var showsPlayerControls: Bool {
        configuration.gameMode != .onlineOGS || ogsClient.hasPlayerRole(in: activeOGSGameId)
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
        guard let targetCount = viewingMoveIndex, targetCount < moves.count else {
            return stones
        }
        var board: [BoardPoint: StoneColor] = [:]
        for move in moves.prefix(targetCount) {
            guard let pt = move.point else { continue }
            board[pt] = move.color
            _ = removeCapturedOpponentGroups(in: &board, around: pt, opponent: move.color.opposite)
        }
        return board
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

    private func setupOGSHandlers(gameId: Int) {
        ogsClient.onGameData = { [weak self] snapshot in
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
            self.stones.removeAll()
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

        ogsClient.onMoveReceived = { [weak self] col, row, moveNumber in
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

        ogsClient.onMoveRejected = { [weak self] in
            guard let self, let pending = self.pendingOptimisticMove else { return }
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

        ogsClient.onUndoAccepted = { [weak self] _ in
            guard let self else { return }
            self.ogsClient.connectToGame(gameId)
        }

        ogsClient.onChatReceived = { [weak self] username, text in
            guard let self else { return }
            let sender: StoneColor
            if let blackName = self.ogsClient.blackPlayerName, username == blackName {
                sender = .black
            } else if let whiteName = self.ogsClient.whitePlayerName, username == whiteName {
                sender = .white
            } else {
                sender = (username == self.ogsClient.currentUser?.username) ? .black : .white
            }
            self.chatMessages.append(ChatMessage(sender: sender, senderName: username, text: text))
            if self.selectedInspectorTab != .chat {
                self.hasUnreadChat = true
            }
        }

        ogsClient.connectToGame(gameId)
    }

    @discardableResult
    func applyMoveLocally(col: Int, row: Int) -> Int {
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
            currentTurn = mover.opposite
            return captured
        } else {
            moves.append(MoveRecord(number: moves.count + 1, color: currentTurn, point: nil))
            currentTurn = currentTurn.opposite
            return 0
        }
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
        configuration = config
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

        if configuration.gameMode == .onlineOGS, let gameId = activeOGSGameId {
            guard hasLoadedOGSGame, !isSpectatingOGS else { return }
            if ogsClient.gamePhase == .stoneRemoval {
                guard stones[point] != nil else { return }
                let isCurrentlyRemoved = ogsClient.removedStones.contains(point)
                ogsClient.setRemovedStones(gameId: gameId, stones: [point], removed: !isCurrentlyRemoved)
                return
            }
            guard stones[point] == nil else { return }
            guard ogsClient.connectionState == .connected else {
                statusMessage = "Connecting to OGS…"
                ogsClient.ensureConnected()
                return
            }
            if let myColor = ogsClient.localPlayerColor {
                guard myColor == currentTurn else {
                    statusMessage = "Not your turn (you are \(myColor.displayName))."
                    return
                }
            } else {
                statusMessage = "Loading game #\(gameId)…"
                ogsClient.connectToGame(gameId)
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
            ogsClient.sendMove(gameId: gameId, row: point.row, col: point.col)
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
        if configuration.gameMode == .onlineOGS, let gameId = activeOGSGameId {
            if let myColor = ogsClient.localPlayerColor, myColor != currentTurn {
                statusMessage = "Not your turn to pass."
                return
            }
            ogsClient.sendPass(gameId: gameId)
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
        if configuration.gameMode == .onlineOGS, let gameId = activeOGSGameId {
            ogsClient.requestUndo(gameId: gameId, moveNumber: moves.count)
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
                let needsAIMove = (currentTurn != configuration.playerColor)
                aiTask = Task { [weak self] in
                    try? await engine.undo(count: actualCount)
                    guard let self, !Task.isCancelled else { return }
                    if needsAIMove {
                        await self.requestAIMove()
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
        guard let gameId = activeOGSGameId, let moveNumber = ogsClient.pendingUndoMoveNumber else { return }
        ogsClient.acceptUndo(gameId: gameId, moveNumber: moveNumber)
    }

    func acceptOGSScore() {
        guard let gameId = activeOGSGameId else { return }
        ogsClient.acceptRemovedStones(gameId: gameId)
        statusMessage = "Score accepted."
    }

    func requestRematch() {
        guard showsPlayerControls else { return }
        if configuration.gameMode == .onlineOGS {
            Task {
                await ogsClient.requestRematch(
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
            await ogsClient.acceptIncomingChallenge()
        }
    }

    func switchToOGSGame(_ newGameId: Int) {
        configuration.ogsGameId = newGameId
        ogsClient.activeGameId = nil
        stones.removeAll()
        moves.removeAll()
        blackCaptures = 0
        whiteCaptures = 0
        chatMessages.removeAll()
        hasUnreadChat = false
        viewingMoveIndex = nil
        stonePlacement = nil
        statusMessage = nil
        connectedOGSGameId = newGameId
        setupOGSHandlers(gameId: newGameId)
    }

    func resignCurrentPlayer() {
        if configuration.gameMode == .onlineOGS, let gameId = activeOGSGameId {
            ogsClient.resignGame(gameId: gameId)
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
        if configuration.gameMode == .onlineOGS, let gameId = activeOGSGameId {
            ogsClient.sendGameChat(gameId: gameId, body: trimmed)
            return
        }
        chatMessages.append(ChatMessage(sender: currentTurn, text: trimmed))
        if selectedInspectorTab != .chat {
            hasUnreadChat = true
        }
    }
}
