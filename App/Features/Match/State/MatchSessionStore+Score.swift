import Foundation
import WeiqiCore

struct ScoreEstimatePosition: Equatable, Sendable {
    let matchID: UUID
    let gameID: Int?
    let moveNumber: Int
    let boardSize: Int
    let ruleset: Ruleset
    let komi: Double
    let playerToMove: StoneColor
    let stones: [BoardPoint: StoneColor]
    let blackCaptures: Int
    let whiteCaptures: Int
    let handicap: Int
    let initialStones: [BoardPoint: StoneColor]
    let moves: [MoveRecord]
    let useKataGo: Bool
}

struct ScoreEstimate: Sendable {
    let blackLead: Double
    let marks: [BoardPoint: StoneColor]

    static func fromKataGo(_ response: String, for position: ScoreEstimatePosition) throws -> Self {
        let lines = response.split(whereSeparator: \.isNewline)
        guard let lead = lines.first(where: { $0.hasPrefix("whiteLead ") }),
              let whiteLead = Double(lead.dropFirst("whiteLead ".count)), whiteLead.isFinite,
              let ownershipIndex = lines.firstIndex(of: "whiteOwnership") else {
            throw KataGoError.gtpError("Invalid score estimate")
        }
        let rows = lines.dropFirst(ownershipIndex + 1).prefix(position.boardSize)
        let ownership = rows.flatMap { $0.split(whereSeparator: \.isWhitespace).compactMap { Double($0) } }
        guard ownership.count == position.boardSize * position.boardSize,
              ownership.allSatisfy({ (-1...1).contains($0) }) else {
            throw KataGoError.gtpError("Invalid ownership map")
        }
        let marks = markedIntersections(for: position, blackOwnership: ownership.map { -$0 })
        return Self(blackLead: -whiteLead, marks: marks)
    }

    private static func markedIntersections(
        for position: ScoreEstimatePosition, blackOwnership: [Double]
    ) -> [BoardPoint: StoneColor] {
        var marks: [BoardPoint: StoneColor] = [:]
        for (index, ownership) in blackOwnership.enumerated() where abs(ownership) >= 0.70 {
            let point = BoardPoint(row: index / position.boardSize, col: index % position.boardSize)
            let color: StoneColor = ownership > 0 ? .black : .white
            if position.stones[point] != color {
                marks[point] = color
            }
        }
        return marks
    }

    static func locally(for position: ScoreEstimatePosition) async throws -> Self {
        // Run the synchronous playout code off the UI actor.
        let task = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            let size = position.boardSize
            var board = [Int32](repeating: 0, count: size * size)
            for (point, color) in position.stones
                where (0..<size).contains(point.row) && (0..<size).contains(point.col) {
                board[point.row * size + point.col] = color == .black ? 1 : -1
            }
            let ownership = LocalScoreEstimator.ownership(
                board: board, boardSize: size, blackToMove: position.playerToMove == .black
            )
            let areaLead = ownership.reduce(0, +)
            let territoryAdjustment = position.ruleset == .japanese
                ? position.blackCaptures - position.whiteCaptures - Int(board.reduce(0, +))
                : -position.handicap
            let marks = markedIntersections(for: position, blackOwnership: ownership.map(Double.init))
            return Self(blackLead: Double(areaLead) + Double(territoryAdjustment) - position.komi, marks: marks)
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }
}

extension MatchSessionStore {
    var canEstimateScore: Bool {
        guard configuration.gameMode == .onlineOGS else { return true }
        guard let game = ogsGame, game.isLoaded, game.supportsScoreEstimate else { return false }
        switch game.gamePhase {
        case .play: return game.allowsLiveScoreEstimate
        case .finished: return true
        case .stoneRemoval: return false
        }
    }

    var scoreEstimatePosition: ScoreEstimatePosition? {
        guard showsScoreEstimate, canEstimateScore else { return nil }
        let position = isReviewingHistory ? replayedBoard : (stones, blackCaptures, whiteCaptures)
        let moveNumber = effectiveViewingMoveNumber
        let toMove = if !isReviewingHistory {
            currentTurn
        } else if let lastMove = moves.prefix(moveNumber).last {
            nextPlayer(after: lastMove.color, moveNumber: moveNumber)
        } else {
            initialPlayer
        }
        let handicap = ogsGame?.handicap ?? 0
        // Use OGS's browser estimator during live games, including when spectating.
        let useKataGo = (configuration.gameMode != .onlineOGS || ogsGame?.gamePhase == .finished) && handicap == 0
        return ScoreEstimatePosition(
            matchID: configuration.id, gameID: configuration.ogsGameId, moveNumber: moveNumber,
            boardSize: configuration.boardSize.rawValue, ruleset: configuration.ruleset,
            komi: configuration.komi, playerToMove: toMove, stones: position.0,
            blackCaptures: position.1, whiteCaptures: position.2, handicap: handicap,
            initialStones: initialStones, moves: useKataGo ? Array(moves.prefix(moveNumber)) : [],
            useKataGo: useKataGo
        )
    }

    func refreshScoreEstimate(for position: ScoreEstimatePosition) async {
        do {
            // Coalesce rapid replay scrubs and optimistic moves followed by their server echo.
            try await Task.sleep(for: .milliseconds(150))
            let result: ScoreEstimate
            if position.useKataGo {
                let engine = scoreAnalysisEngine ?? KataGoEngine()
                scoreAnalysisEngine = engine
                if let analysis = try? await engine.estimateScore(for: position) {
                    result = analysis
                } else {
                    try Task.checkCancellation()
                    result = try await ScoreEstimate.locally(for: position)
                }
            } else {
                result = try await ScoreEstimate.locally(for: position)
            }
            guard !Task.isCancelled, scoreEstimatePosition == position else { return }
            scoreEstimate = (position, result)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, scoreEstimatePosition == position else { return }
            scoreEstimate = nil
        }
    }

    func stopScoreEstimate() {
        showsScoreEstimate = false
        scoreEstimate = nil
        scoreAnalysisEngine = nil
    }
}
