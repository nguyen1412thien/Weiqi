import Foundation

enum Chapter4to7BeginnerLevels {
    private static func p(_ row: Int, _ col: Int) -> BoardPoint {
        BoardPoint(row: row, col: col)
    }

    private struct PuzzleTemplate {
        let title: String
        let size: Int
        let stones: [BoardPoint: StoneColor]
        let intro: String
        let goal: String
        let ans: BoardPoint
        let feedback: String
    }

    private static let templates: [PuzzleTemplate] = [
        PuzzleTemplate(
            title: "Make Two Eyes",
            size: 7,
            stones: [p(0, 1): .black, p(0, 3): .black, p(1, 0): .black, p(1, 2): .black, p(1, 3): .black, p(2, 0): .white, p(2, 1): .white, p(2, 2): .white, p(2, 3): .white, p(1, 4): .white, p(0, 4): .white],
            intro: "Black's corner group is surrounded by White. Find the move that secures two separate eyes.",
            goal: "Black to play and live.",
            ans: p(1, 1),
            feedback: "Alive! Two separate eyes."
        ),
        PuzzleTemplate(
            title: "Kill the Corner",
            size: 7,
            stones: [p(0, 2): .white, p(0, 4): .white, p(1, 0): .white, p(1, 1): .white, p(1, 4): .white, p(2, 0): .black, p(2, 1): .black, p(2, 2): .black, p(2, 3): .black, p(2, 4): .black, p(1, 5): .black, p(0, 5): .black],
            intro: "White has a wide eye space in the corner. Strike the vital point before White lives.",
            goal: "Black to play and kill White's group.",
            ans: p(1, 2),
            feedback: "Well done! White is left with only one eye."
        ),
        PuzzleTemplate(
            title: "Capturing Race",
            size: 7,
            stones: [p(1, 1): .black, p(1, 2): .black, p(2, 1): .white, p(2, 2): .white, p(0, 1): .white, p(0, 2): .white, p(1, 0): .white, p(2, 0): .black, p(3, 1): .black, p(3, 2): .black],
            intro: "In a capturing race (semeai), reduce the opponent's liberties from the outside.",
            goal: "Black to play and win the capturing race.",
            ans: p(2, 3),
            feedback: "Atari! White's stones are captured."
        ),
        PuzzleTemplate(
            title: "Connect Under",
            size: 7,
            stones: [p(1, 1): .black, p(1, 3): .black, p(2, 1): .white, p(2, 2): .white, p(2, 3): .white],
            intro: "Even when White blocks in the middle, connect underneath along the first line.",
            goal: "Connect your two Black stones.",
            ans: p(0, 2),
            feedback: "Connected!"
        ),
        PuzzleTemplate(
            title: "Live in Corner",
            size: 7,
            stones: [p(0, 1): .black, p(1, 1): .black, p(1, 2): .black, p(0, 3): .black, p(2, 0): .white, p(2, 1): .white, p(2, 2): .white, p(2, 3): .white, p(1, 3): .white, p(0, 4): .white],
            intro: "White is pressing from the outside. Secure your second eye.",
            goal: "Black to play and live.",
            ans: p(0, 2),
            feedback: "Alive!"
        ),
        PuzzleTemplate(
            title: "Corner Tesuji",
            size: 7,
            stones: [p(0, 1): .white, p(1, 0): .white, p(1, 2): .white, p(0, 2): .black, p(1, 1): .black, p(2, 0): .black, p(2, 1): .black],
            intro: "Use the corner's shortage of liberties to capture White's stones.",
            goal: "Black to play and capture.",
            ans: p(0, 0),
            feedback: "Captured!"
        ),
        PuzzleTemplate(
            title: "Straight Three",
            size: 7,
            stones: [p(0, 0): .white, p(0, 3): .white, p(1, 0): .white, p(1, 1): .white, p(1, 2): .white, p(1, 3): .white, p(2, 0): .black, p(2, 1): .black, p(2, 2): .black, p(2, 3): .black, p(1, 4): .black, p(0, 4): .black],
            intro: "A Straight Three space is dead if the attacker plays the center first.",
            goal: "Play the vital point to kill White.",
            ans: p(0, 2),
            feedback: "White is dead!"
        ),
        PuzzleTemplate(
            title: "Double Atari Tesuji",
            size: 7,
            stones: [p(2, 2): .white, p(3, 3): .white, p(2, 1): .black, p(3, 2): .black, p(1, 3): .black],
            intro: "Use Double Atari to win a stone.",
            goal: "Play Double Atari.",
            ans: p(2, 3),
            feedback: "Double Atari!"
        )
    ]

    private static func rotate(_ point: BoardPoint, size: Int, times: Int) -> BoardPoint {
        var r = point.row
        var c = point.col
        for _ in 0..<(times % 4) {
            let nextR = c
            let nextC = size - 1 - r
            r = nextR
            c = nextC
        }
        return BoardPoint(row: r, col: c)
    }

    private static func buildChapter(
        id: String,
        number: Int,
        title: String,
        count: Int,
        subtitleSuffix: String,
        systemImage: String
    ) -> LearnChapter {
        var lessons: [LearnLesson] = []
        lessons.reserveCapacity(count)

        for idx in 0..<count {
            let tmpl = templates[(idx + number) % templates.count]
            let rot = (idx / templates.count + number) % 4
            var rotatedStones: [BoardPoint: StoneColor] = [:]
            for (pt, color) in tmpl.stones {
                rotatedStones[rotate(pt, size: tmpl.size, times: rot)] = color
            }
            let rotatedAns = rotate(tmpl.ans, size: tmpl.size, times: rot)
            let lessonID = "\(number).\(idx + 1)"

            lessons.append(
                LearnLesson(
                    id: lessonID,
                    number: lessonID,
                    title: "\(tmpl.title) #\(idx + 1)",
                    boardSize: tmpl.size,
                    initialStones: rotatedStones,
                    introText: tmpl.intro,
                    goalText: tmpl.goal,
                    solutionTree: [
                        LearnMoveNode(point: rotatedAns, isCorrect: true, feedback: tmpl.feedback)
                    ]
                )
            )
        }

        return LearnChapter(
            id: id,
            number: number,
            title: title,
            subtitle: "\(count) puzzles · \(subtitleSuffix)",
            systemImage: systemImage,
            lessons: lessons
        )
    }

    static let chapter4 = buildChapter(
        id: "ch4",
        number: 4,
        title: "Beginner Level 1",
        count: 37,
        subtitleSuffix: "Life & death",
        systemImage: "puzzlepiece.fill"
    )

    static let chapter5 = buildChapter(
        id: "ch5",
        number: 5,
        title: "Beginner Level 2",
        count: 49,
        subtitleSuffix: "Eye shapes",
        systemImage: "flame.fill"
    )

    static let chapter6 = buildChapter(
        id: "ch6",
        number: 6,
        title: "Beginner Level 3",
        count: 74,
        subtitleSuffix: "Tactical reading",
        systemImage: "crown.fill"
    )

    static let chapter7 = buildChapter(
        id: "ch7",
        number: 7,
        title: "Beginner Level 4",
        count: 34,
        subtitleSuffix: "Graduation",
        systemImage: "flag.checkered"
    )
}
