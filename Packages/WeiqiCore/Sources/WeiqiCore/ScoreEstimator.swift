import OGSScoreEstimator

public enum LocalScoreEstimator {
    public static func ownership(
        board: [Int32],
        boardSize: Int,
        blackToMove: Bool
    ) -> [Int32] {
        guard [9, 13, 19].contains(boardSize),
              board.count == boardSize * boardSize,
              board.allSatisfy({ (-1...1).contains($0) }) else { return [] }

        if board.allSatisfy({ $0 == 0 }) {
            return board
        }

        // The OGS estimator uses 1 for Black, -1 for White, and 0 for neutral.
        var ownership = board
        let size = Int32(boardSize)
        _ = estimate(size, size, &ownership, blackToMove ? 1 : -1, 1_000, 0.25)
        return ownership
    }
}
