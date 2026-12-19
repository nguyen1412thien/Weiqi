import Foundation

enum Chapter4to7BeginnerLevels {
    private struct OGSPuzzleJSON: Decodable {
        let ogsId: Int
        let name: String
        let size: Int
        let player: String
        let black: [[Int]]
        let white: [[Int]]
        let path: [[Int]]
    }

    private static let loadedPuzzles: [OGSPuzzleJSON] = {
        guard let url = Bundle.main.url(forResource: "ogs_beginner_puzzles", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([OGSPuzzleJSON].self, from: data) else {
            return []
        }
        return decoded
    }()

    private static func buildSolutionTree(from path: [[Int]], index: Int = 0) -> [LearnMoveNode] {
        guard index < path.count else { return [] }
        let move = path[index]
        guard move.count == 2 else { return [] }
        let pt = BoardPoint(row: move[0], col: move[1])

        if index + 1 < path.count {
            let replyArr = path[index + 1]
            let replyPt = replyArr.count == 2 ? BoardPoint(row: replyArr[0], col: replyArr[1]) : nil
            let next = buildSolutionTree(from: path, index: index + 2)
            return [
                LearnMoveNode(
                    point: pt,
                    isCorrect: true,
                    feedback: next.isEmpty ? "Solved! Great tactical reading." : "Good move! Keep reading the sequence.",
                    opponentReply: replyPt,
                    nextNodes: next
                )
            ]
        } else {
            return [
                LearnMoveNode(
                    point: pt,
                    isCorrect: true,
                    feedback: "Solved! Great tactical reading."
                )
            ]
        }
    }

    private static func makeChapter(
        id: String,
        number: Int,
        title: String,
        subtitleSuffix: String,
        systemImage: String,
        slice: ArraySlice<OGSPuzzleJSON>
    ) -> LearnChapter {
        let lessons: [LearnLesson] = slice.enumerated().map { idx, item in
            var stones: [BoardPoint: StoneColor] = [:]
            for pt in item.black where pt.count == 2 {
                stones[BoardPoint(row: pt[0], col: pt[1])] = .black
            }
            for pt in item.white where pt.count == 2 {
                stones[BoardPoint(row: pt[0], col: pt[1])] = .white
            }
            let playerColor: StoneColor = item.player == "white" ? .white : .black
            let lessonID = "\(number).\(idx + 1)"
            let colorName = playerColor == .black ? "Black" : "White"

            return LearnLesson(
                id: lessonID,
                number: lessonID,
                title: item.name,
                boardSize: item.size,
                playerColor: playerColor,
                initialTurn: playerColor,
                initialStones: stones,
                introText: "Official OGS puzzle (#\(item.ogsId)). Read the board carefully and find the best move.",
                goalText: "\(colorName) to play and solve the puzzle.",
                solutionTree: buildSolutionTree(from: item.path)
            )
        }

        return LearnChapter(
            id: id,
            number: number,
            title: title,
            subtitle: "\(lessons.count) puzzles · \(subtitleSuffix)",
            systemImage: systemImage,
            lessons: lessons
        )
    }

    static let chapter4: LearnChapter = {
        let all = loadedPuzzles
        let end = min(12, all.count)
        return makeChapter(
            id: "ch4",
            number: 4,
            title: "Beginner Level 1",
            subtitleSuffix: "OGS Tsumego",
            systemImage: "puzzlepiece.fill",
            slice: all[0..<end]
        )
    }()

    static let chapter5: LearnChapter = {
        let all = loadedPuzzles
        let start = min(12, all.count)
        let end = min(24, all.count)
        return makeChapter(
            id: "ch5",
            number: 5,
            title: "Beginner Level 2",
            subtitleSuffix: "OGS Tsumego",
            systemImage: "flame.fill",
            slice: all[start..<end]
        )
    }()

    static let chapter6: LearnChapter = {
        let all = loadedPuzzles
        let start = min(24, all.count)
        let end = min(36, all.count)
        return makeChapter(
            id: "ch6",
            number: 6,
            title: "Beginner Level 3",
            subtitleSuffix: "OGS Tsumego",
            systemImage: "crown.fill",
            slice: all[start..<end]
        )
    }()

    static let chapter7: LearnChapter = {
        let all = loadedPuzzles
        let start = min(36, all.count)
        return makeChapter(
            id: "ch7",
            number: 7,
            title: "Beginner Level 4",
            subtitleSuffix: "OGS Tsumego",
            systemImage: "flag.checkered",
            slice: all[start..<all.count]
        )
    }()
}
