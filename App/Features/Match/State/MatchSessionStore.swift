import Foundation
import Observation

@Observable
@MainActor
final class MatchSessionStore {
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

    init(configuration: MatchConfiguration = MatchConfiguration()) {
        self.configuration = configuration
    }

    var lastMovePoint: BoardPoint? {
        moves.last?.point
    }

    var canUndo: Bool {
        !moves.isEmpty
    }

    var windowSubtitle: String {
        "\(configuration.boardSize.label) · \(configuration.gameMode.rawValue) · \(configuration.ruleset.rawValue) · Move \(moves.count)"
    }

    func startNewMatch(with config: MatchConfiguration) {
        configuration = config
        stones.removeAll()
        moves.removeAll()
        currentTurn = .black
        blackCaptures = 0
        whiteCaptures = 0
        chatMessages.removeAll()
        hasUnreadChat = false
        statusMessage = nil
        isShowingNewMatchSheet = false
    }

    func changeBoardSize(_ size: BoardSize) {
        var next = configuration
        next.boardSize = size
        startNewMatch(with: next)
    }

    func placeStone(at point: BoardPoint) {
        let size = configuration.boardSize.rawValue
        guard point.row >= 0, point.row < size,
              point.col >= 0, point.col < size,
              stones[point] == nil else {
            return
        }

        // TODO(Milestone 1): Replace UI-shell placement with WeiqiCore rule engine (captures, suicide, ko).
        stones[point] = currentTurn
        moves.append(MoveRecord(number: moves.count + 1, color: currentTurn, point: point))
        currentTurn = currentTurn.opposite
        statusMessage = nil
    }

    func passTurn() {
        moves.append(MoveRecord(number: moves.count + 1, color: currentTurn, point: nil))
        currentTurn = currentTurn.opposite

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
        guard let last = moves.popLast() else { return }
        if let pt = last.point {
            stones.removeValue(forKey: pt)
        }
        currentTurn = last.color
        statusMessage = nil
    }

    func resignCurrentPlayer() {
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
        chatMessages.append(ChatMessage(sender: currentTurn, text: trimmed))
        if selectedInspectorTab != .chat {
            hasUnreadChat = true
        }
    }
}
