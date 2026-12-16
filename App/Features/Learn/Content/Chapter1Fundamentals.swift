import Foundation

enum Chapter1Fundamentals {
    static let chapter = LearnChapter(
        id: "ch1",
        number: 1,
        title: "Fundamentals",
        subtitle: "7 lessons · Core rules",
        systemImage: "book.fill",
        lessons: [
            lesson1TheGameOfGo,
            lesson2SelfCapture,
            lesson3Eyes,
            lesson4Ko,
            lesson5Territory,
            lesson6EndOfGame,
            lesson7TheBoard
        ]
    )

    // 1.1 The Game of Go (5x5)
    private static let lesson1TheGameOfGo = LearnLesson(
        id: "1.1",
        number: "1.1",
        title: "The Game of Go",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 1, col: 1): .black,
            BoardPoint(row: 2, col: 1): .black,
            BoardPoint(row: 3, col: 1): .black,
            BoardPoint(row: 1, col: 2): .black,
            BoardPoint(row: 3, col: 2): .black,
            BoardPoint(row: 1, col: 3): .black,
            BoardPoint(row: 3, col: 3): .black
        ],
        introText: "Go is a game of surrounding territory. Players take turns placing Black and White stones on the intersections of the grid.",
        goalText: "Place a Black stone at D3 (the highlighted intersection) to complete the enclosure and surround the center point.",
        markers: [
            BoardMarker(point: BoardPoint(row: 2, col: 3), kind: .highlight)
        ],
        solutionTree: [
            LearnMoveNode(
                point: BoardPoint(row: 2, col: 3),
                isCorrect: true,
                feedback: "Great! You surrounded the empty intersection at C3. That empty space inside your wall is your territory.",
                markersOverride: [
                    BoardMarker(point: BoardPoint(row: 2, col: 2), kind: .territoryBlack)
                ]
            )
        ],
        wrongMoveFeedback: "Try placing your stone at the highlighted intersection D3 to close the wall."
    )

    // 1.2 Self-capture (5x5)
    private static let lesson2SelfCapture = LearnLesson(
        id: "1.2",
        number: "1.2",
        title: "Self-capture",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 0, col: 2): .white,
            BoardPoint(row: 1, col: 1): .white,
            BoardPoint(row: 1, col: 3): .white,
            BoardPoint(row: 2, col: 2): .white
        ],
        introText: "A stone needs at least one empty adjacent intersection (a liberty) to stay on the board. Placing a stone with zero liberties that captures nothing is illegal self-capture.",
        goalText: "Notice that C4 is completely surrounded by White. Instead of playing inside, place a Black stone at B5 to reduce White's liberties from the outside.",
        markers: [
            BoardMarker(point: BoardPoint(row: 1, col: 2), kind: .cross),
            BoardMarker(point: BoardPoint(row: 0, col: 1), kind: .highlight)
        ],
        solutionTree: [
            LearnMoveNode(
                point: BoardPoint(row: 1, col: 2),
                isCorrect: false,
                feedback: "Illegal self-capture! Playing at C4 leaves your stone with 0 liberties and captures nothing."
            ),
            LearnMoveNode(
                point: BoardPoint(row: 0, col: 1),
                isCorrect: true,
                feedback: "Correct! You cannot play inside C4, so you attack from the outside."
            )
        ]
    )

    // 1.3 Eyes (5x5)
    private static let lesson3Eyes = LearnLesson(
        id: "1.3",
        number: "1.3",
        title: "Eyes",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 0, col: 1): .black,
            BoardPoint(row: 0, col: 3): .black,
            BoardPoint(row: 1, col: 0): .black,
            BoardPoint(row: 1, col: 1): .black,
            BoardPoint(row: 1, col: 2): .black,
            BoardPoint(row: 1, col: 3): .black,
            BoardPoint(row: 1, col: 4): .black
        ],
        introText: "An empty intersection completely surrounded by your stones is called an 'eye'. A group with two separate eyes can never be captured because the opponent cannot play in either eye.",
        goalText: "Black has one eye at B5 and another at D5. Play at C5 to connect the top? No—don't fill your own eyes! Play at D3 to expand your territory below instead.",
        markers: [
            BoardMarker(point: BoardPoint(row: 0, col: 2), kind: .triangle),
            BoardMarker(point: BoardPoint(row: 0, col: 4), kind: .triangle),
            BoardMarker(point: BoardPoint(row: 2, col: 3), kind: .highlight)
        ],
        solutionTree: [
            LearnMoveNode(
                point: BoardPoint(row: 0, col: 2),
                isCorrect: false,
                feedback: "Careful! Filling your own eye reduces your group's protection."
            ),
            LearnMoveNode(
                point: BoardPoint(row: 2, col: 3),
                isCorrect: true,
                feedback: "Well done! Your two eyes at C5 and E5 keep the top group alive forever."
            )
        ]
    )

    // 1.4 Ko (5x5)
    private static let lesson4Ko = LearnLesson(
        id: "1.4",
        number: "1.4",
        title: "Ko",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 1, col: 2): .black,
            BoardPoint(row: 2, col: 1): .black,
            BoardPoint(row: 3, col: 2): .black,
            BoardPoint(row: 2, col: 3): .white,
            BoardPoint(row: 1, col: 3): .white,
            BoardPoint(row: 3, col: 3): .white,
            BoardPoint(row: 2, col: 4): .white
        ],
        introText: "When a single stone captures a single stone in a repeating shape (called a Ko), the opponent is not allowed to immediately recapture—otherwise the game could loop forever.",
        goalText: "Capture White's stone at D3 by playing at C3.",
        markers: [
            BoardMarker(point: BoardPoint(row: 2, col: 2), kind: .highlight)
        ],
        solutionTree: [
            LearnMoveNode(
                point: BoardPoint(row: 2, col: 2),
                isCorrect: true,
                feedback: "Nice capture! You created a Ko. White cannot immediately recapture at D3 on the next turn."
            )
        ]
    )

    // 1.5 Territory (5x5)
    private static let lesson5Territory = LearnLesson(
        id: "1.5",
        number: "1.5",
        title: "Territory",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 0, col: 2): .black,
            BoardPoint(row: 1, col: 2): .black,
            BoardPoint(row: 2, col: 2): .black,
            BoardPoint(row: 3, col: 2): .black,
            BoardPoint(row: 4, col: 2): .black,
            BoardPoint(row: 0, col: 3): .white,
            BoardPoint(row: 1, col: 3): .white,
            BoardPoint(row: 2, col: 3): .white,
            BoardPoint(row: 3, col: 3): .white
        ],
        introText: "At the end of the game, each empty intersection you surround counts as 1 point of territory, plus 1 point for each opponent stone you captured.",
        goalText: "Black already controls the left side (10 points). White forgot to close the bottom at D1! Play at D1 to invade White's territory.",
        markers: [
            BoardMarker(point: BoardPoint(row: 0, col: 0), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 1, col: 0), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 2, col: 0), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 3, col: 0), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 4, col: 0), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 0, col: 1), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 1, col: 1), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 2, col: 1), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 3, col: 1), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 4, col: 1), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 4, col: 3), kind: .highlight)
        ],
        solutionTree: [
            LearnMoveNode(
                point: BoardPoint(row: 4, col: 3),
                isCorrect: true,
                feedback: "Good eye! Always check that your territory borders are completely sealed."
            )
        ]
    )

    // 1.6 End of the Game (5x5)
    private static let lesson6EndOfGame = LearnLesson(
        id: "1.6",
        number: "1.6",
        title: "End of the Game",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 0, col: 2): .black,
            BoardPoint(row: 1, col: 2): .black,
            BoardPoint(row: 2, col: 2): .black,
            BoardPoint(row: 3, col: 2): .black,
            BoardPoint(row: 4, col: 2): .black,
            BoardPoint(row: 0, col: 3): .white,
            BoardPoint(row: 1, col: 3): .white,
            BoardPoint(row: 2, col: 3): .white,
            BoardPoint(row: 3, col: 3): .white,
            BoardPoint(row: 4, col: 3): .white
        ],
        introText: "When both borders are completely sealed and neither player can gain any more points, players pass their turn. Two consecutive passes end the game.",
        goalText: "Both territories are sealed. Click 'Pass' below to finish the game.",
        allowPass: true,
        markers: [
            BoardMarker(point: BoardPoint(row: 2, col: 0), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 2, col: 1), kind: .territoryBlack),
            BoardMarker(point: BoardPoint(row: 2, col: 4), kind: .territoryWhite)
        ],
        solutionTree: [
            LearnMoveNode(
                point: nil,
                isCorrect: true,
                feedback: "Exactly right! Passing when no useful moves remain ends the game cleanly."
            )
        ],
        wrongMoveFeedback: "Playing inside your own territory reduces your score. Click 'Pass' instead!"
    )

    // 1.7 The Board (9x9)
    private static let lesson7TheBoard = LearnLesson(
        id: "1.7",
        number: "1.7",
        title: "The Board",
        boardSize: 9,
        introText: "At the start of a game, corners are the easiest places to surround territory because the edges of the board act as two natural walls. Sides come second, and the center is hardest.",
        goalText: "Play your opening stone on a 3-3 or 4-4 corner point (for example, C7 or G7).",
        markers: [
            BoardMarker(point: BoardPoint(row: 2, col: 2), kind: .highlight),
            BoardMarker(point: BoardPoint(row: 2, col: 6), kind: .highlight),
            BoardMarker(point: BoardPoint(row: 6, col: 2), kind: .highlight),
            BoardMarker(point: BoardPoint(row: 6, col: 6), kind: .highlight)
        ],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 2, col: 2), isCorrect: true, feedback: "Great opening move in the corner!"),
            LearnMoveNode(point: BoardPoint(row: 2, col: 6), isCorrect: true, feedback: "Great opening move in the corner!"),
            LearnMoveNode(point: BoardPoint(row: 6, col: 2), isCorrect: true, feedback: "Great opening move in the corner!"),
            LearnMoveNode(point: BoardPoint(row: 6, col: 6), isCorrect: true, feedback: "Great opening move in the corner!")
        ],
        wrongMoveFeedback: "Start in one of the highlighted corner points (C7, G7, C3, or G3) where territory is easiest to build."
    )
}
