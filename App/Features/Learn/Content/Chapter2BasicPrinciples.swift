import Foundation

enum Chapter2BasicPrinciples {
    static let chapter = LearnChapter(
        id: "ch2",
        number: 2,
        title: "Basic Principles",
        subtitle: "18 lessons · Tactics & life",
        systemImage: "sparkles",
        lessons: [
            lesson201Liberties,
            lesson202Chains,
            lesson203Atari,
            lesson204CountAtari,
            lesson205CaptureStone,
            lesson206CaptureChain,
            lesson207BothAtari,
            lesson208Escape,
            lesson209FindEscape,
            lesson210CreateOpening,
            lesson211Connect,
            lesson212Cut,
            lesson213SelfCapture,
            lesson214Eye,
            lesson215Ko,
            lesson216GroupAlive,
            lesson217TwoEyes,
            lesson218CaptureGroup
        ]
    )

    // 2.1 Liberties
    private static let lesson201Liberties = LearnLesson(
        id: "2.1",
        number: "2.1",
        title: "Liberties",
        boardSize: 5,
        initialStones: [BoardPoint(row: 2, col: 2): .white],
        introText: "Every stone on the board needs empty adjacent intersections, called liberties, to survive. A stone in the center has 4 liberties.",
        goalText: "Take one of White's 4 liberties by playing next to it.",
        markers: [
            BoardMarker(point: BoardPoint(row: 1, col: 2), kind: .libertyDot),
            BoardMarker(point: BoardPoint(row: 3, col: 2), kind: .libertyDot),
            BoardMarker(point: BoardPoint(row: 2, col: 1), kind: .libertyDot),
            BoardMarker(point: BoardPoint(row: 2, col: 3), kind: .libertyDot)
        ],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 1, col: 2), isCorrect: true, feedback: "Good! White now has 3 liberties left."),
            LearnMoveNode(point: BoardPoint(row: 3, col: 2), isCorrect: true, feedback: "Good! White now has 3 liberties left."),
            LearnMoveNode(point: BoardPoint(row: 2, col: 1), isCorrect: true, feedback: "Good! White now has 3 liberties left."),
            LearnMoveNode(point: BoardPoint(row: 2, col: 3), isCorrect: true, feedback: "Good! White now has 3 liberties left.")
        ]
    )

    // 2.2 Chains
    private static let lesson202Chains = LearnLesson(
        id: "2.2",
        number: "2.2",
        title: "Chains",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 2, col: 1): .black,
            BoardPoint(row: 2, col: 3): .black
        ],
        introText: "Stones of the same color placed directly next to each other horizontally or vertically form a chain (group) and share their liberties.",
        goalText: "Connect your two Black stones at B3 and D3 into a single strong chain by playing at C3.",
        markers: [BoardMarker(point: BoardPoint(row: 2, col: 2), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 2, col: 2), isCorrect: true, feedback: "Connected! The three stones now share 8 liberties together.")
        ]
    )

    // 2.3 Atari
    private static let lesson203Atari = LearnLesson(
        id: "2.3",
        number: "2.3",
        title: "Atari",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 2, col: 2): .white,
            BoardPoint(row: 1, col: 2): .black,
            BoardPoint(row: 3, col: 2): .black
        ],
        introText: "When a stone or chain is reduced to just 1 liberty, it is in 'Atari'—one move away from being captured.",
        goalText: "Put the White stone at C3 in Atari by taking one of its two remaining liberties.",
        markers: [
            BoardMarker(point: BoardPoint(row: 2, col: 1), kind: .libertyDot),
            BoardMarker(point: BoardPoint(row: 2, col: 3), kind: .libertyDot)
        ],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 2, col: 1), isCorrect: true, feedback: "Atari! White has only 1 liberty left."),
            LearnMoveNode(point: BoardPoint(row: 2, col: 3), isCorrect: true, feedback: "Atari! White has only 1 liberty left.")
        ]
    )

    // 2.4 Count Atari
    private static let lesson204CountAtari = LearnLesson(
        id: "2.4",
        number: "2.4",
        title: "Count Atari",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 1, col: 1): .white,
            BoardPoint(row: 1, col: 2): .white,
            BoardPoint(row: 0, col: 1): .black,
            BoardPoint(row: 0, col: 2): .black,
            BoardPoint(row: 1, col: 0): .black,
            BoardPoint(row: 2, col: 1): .black,
            BoardPoint(row: 2, col: 2): .black
        ],
        introText: "Before attacking, count the liberties of the target chain. This 2-stone White chain has only 1 liberty left—or wait, let's check!",
        goalText: "Play at the only remaining liberty of the White chain (D4) to capture both stones.",
        markers: [BoardMarker(point: BoardPoint(row: 1, col: 3), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 1, col: 3), isCorrect: true, feedback: "Captured! Counting liberties accurately wins tactical fights.")
        ]
    )

    // 2.5 Capture Stone
    private static let lesson205CaptureStone = LearnLesson(
        id: "2.5",
        number: "2.5",
        title: "Capture Stone",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 0, col: 4): .white,
            BoardPoint(row: 0, col: 3): .black
        ],
        introText: "Stones in the corner only have 2 liberties to start with, making them easy to surround.",
        goalText: "Capture the White corner stone at E5 by taking its last liberty at E4.",
        markers: [BoardMarker(point: BoardPoint(row: 1, col: 4), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 1, col: 4), isCorrect: true, feedback: "Captured! Corner stones have the fewest liberties.")
        ]
    )

    // 2.6 Capture Chain
    private static let lesson206CaptureChain = LearnLesson(
        id: "2.6",
        number: "2.6",
        title: "Capture Chain",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 2, col: 1): .white,
            BoardPoint(row: 2, col: 2): .white,
            BoardPoint(row: 1, col: 1): .black,
            BoardPoint(row: 1, col: 2): .black,
            BoardPoint(row: 3, col: 1): .black,
            BoardPoint(row: 3, col: 2): .black,
            BoardPoint(row: 2, col: 0): .black
        ],
        introText: "When a chain loses its last liberty, every stone in the chain is captured and removed from the board at once.",
        goalText: "Capture the White chain by playing at D3.",
        markers: [BoardMarker(point: BoardPoint(row: 2, col: 3), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 2, col: 3), isCorrect: true, feedback: "Clean capture! Both White stones are removed.")
        ]
    )

    // 2.7 Both Atari
    private static let lesson207BothAtari = LearnLesson(
        id: "2.7",
        number: "2.7",
        title: "Both Atari",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 2, col: 2): .white,
            BoardPoint(row: 1, col: 2): .black,
            BoardPoint(row: 3, col: 2): .black,
            BoardPoint(row: 2, col: 1): .black,
            BoardPoint(row: 1, col: 1): .white,
            BoardPoint(row: 2, col: 0): .white,
            BoardPoint(row: 3, col: 1): .white
        ],
        introText: "Sometimes both your stone and the opponent's stone are in Atari! Whoever captures first wins the race.",
        goalText: "Your stone at B3 and White's stone at C3 are both in Atari. Capture White's stone at C3 by playing at D3!",
        markers: [BoardMarker(point: BoardPoint(row: 2, col: 3), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 2, col: 3), isCorrect: true, feedback: "Well played! Capturing White's stone immediately gives your B3 stone more liberties.")
        ]
    )

    // 2.8 Escape
    private static let lesson208Escape = LearnLesson(
        id: "2.8",
        number: "2.8",
        title: "Escape",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 2, col: 2): .black,
            BoardPoint(row: 1, col: 2): .white,
            BoardPoint(row: 3, col: 2): .white,
            BoardPoint(row: 2, col: 1): .white
        ],
        introText: "When your stone is in Atari, you can often save it by extending into an open intersection to gain more liberties.",
        goalText: "Your Black stone at C3 is in Atari! Extend to D3 to escape.",
        markers: [BoardMarker(point: BoardPoint(row: 2, col: 3), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 2, col: 3), isCorrect: true, feedback: "Escaped! Your chain now has 3 liberties.")
        ]
    )

    // 2.9 Find Escape
    private static let lesson209FindEscape = LearnLesson(
        id: "2.9",
        number: "2.9",
        title: "Find Escape",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 1, col: 1): .black,
            BoardPoint(row: 0, col: 1): .white,
            BoardPoint(row: 1, col: 0): .white,
            BoardPoint(row: 2, col: 1): .white
        ],
        introText: "Find the only direction where your stone can extend and gain liberties.",
        goalText: "Save your Black stone at B4 by extending to C4.",
        markers: [BoardMarker(point: BoardPoint(row: 1, col: 2), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 1, col: 2), isCorrect: true, feedback: "Nice escape! Always check which way leads to open space.")
        ]
    )

    // 2.10 Create Opening
    private static let lesson210CreateOpening = LearnLesson(
        id: "2.10",
        number: "2.10",
        title: "Create Opening",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 2, col: 2): .black,
            BoardPoint(row: 1, col: 2): .white,
            BoardPoint(row: 2, col: 1): .white,
            BoardPoint(row: 3, col: 2): .white,
            BoardPoint(row: 2, col: 3): .white,
            BoardPoint(row: 1, col: 3): .black,
            BoardPoint(row: 3, col: 3): .black
        ],
        introText: "If you are surrounded, look at the surrounding enemy stones—if one of them is in Atari, capturing it opens a way out!",
        goalText: "Capture White's stone at D3 by playing at E3 to break out.",
        markers: [BoardMarker(point: BoardPoint(row: 2, col: 4), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 2, col: 4), isCorrect: true, feedback: "Breakthrough! Capturing the surrounding stone saved your center stone.")
        ]
    )

    // 2.11 Connect
    private static let lesson211Connect = LearnLesson(
        id: "2.11",
        number: "2.11",
        title: "Connect",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 1, col: 2): .black,
            BoardPoint(row: 3, col: 2): .black,
            BoardPoint(row: 2, col: 1): .white,
            BoardPoint(row: 2, col: 3): .white
        ],
        introText: "Keeping your stones connected prevents the opponent from splitting them into weak groups.",
        goalText: "White is threatening to cut between C4 and C2. Play at C3 to connect your stones.",
        markers: [BoardMarker(point: BoardPoint(row: 2, col: 2), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 2, col: 2), isCorrect: true, feedback: "Solid connection! Your stones now form one unified group.")
        ]
    )

    // 2.12 Cut
    private static let lesson212Cut = LearnLesson(
        id: "2.12",
        number: "2.12",
        title: "Cut",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 1, col: 2): .white,
            BoardPoint(row: 3, col: 2): .white,
            BoardPoint(row: 2, col: 1): .black,
            BoardPoint(row: 2, col: 3): .black
        ],
        introText: "Just as you want to connect your own stones, you want to cut your opponent's stones apart so they have to defend two separate groups.",
        goalText: "Play at C3 to cut White's stones apart!",
        markers: [BoardMarker(point: BoardPoint(row: 2, col: 2), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 2, col: 2), isCorrect: true, feedback: "Great cut! White's two stones are now separated.")
        ]
    )

    // 2.13 Self-capture (Capture exception)
    private static let lesson213SelfCapture = LearnLesson(
        id: "2.13",
        number: "2.13",
        title: "Self-capture",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 0, col: 1): .white,
            BoardPoint(row: 1, col: 0): .white,
            BoardPoint(row: 0, col: 2): .black,
            BoardPoint(row: 1, col: 1): .black,
            BoardPoint(row: 2, col: 0): .black
        ],
        introText: "Remember: playing in a spot with 0 liberties is illegal UNLESS that move immediately captures opponent stones.",
        goalText: "Playing at A5 looks like self-capture, but it captures White's two stones at B5 and A4! Play at A5.",
        markers: [BoardMarker(point: BoardPoint(row: 0, col: 0), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 0, col: 0), isCorrect: true, feedback: "Legal and effective! Capturing takes priority over self-capture.")
        ]
    )

    // 2.14 Eye
    private static let lesson214Eye = LearnLesson(
        id: "2.14",
        number: "2.14",
        title: "Eye",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 0, col: 1): .black,
            BoardPoint(row: 1, col: 0): .black,
            BoardPoint(row: 1, col: 1): .black,
            BoardPoint(row: 0, col: 3): .black,
            BoardPoint(row: 1, col: 2): .black
        ],
        introText: "Forming a true eye requires controlling the surrounding intersections so the opponent cannot turn it into a 'false eye'.",
        goalText: "Complete the second eye in the top-right by playing at D4.",
        markers: [BoardMarker(point: BoardPoint(row: 1, col: 3), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 1, col: 3), isCorrect: true, feedback: "Nice! Now you have a clean eye shape.")
        ]
    )

    // 2.15 Ko
    private static let lesson215Ko = LearnLesson(
        id: "2.15",
        number: "2.15",
        title: "Ko",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 1, col: 1): .black,
            BoardPoint(row: 2, col: 0): .black,
            BoardPoint(row: 3, col: 1): .black,
            BoardPoint(row: 2, col: 2): .white,
            BoardPoint(row: 1, col: 2): .white,
            BoardPoint(row: 3, col: 2): .white,
            BoardPoint(row: 2, col: 3): .white
        ],
        introText: "Practice spotting a Ko capture. Capturing White's stone at C3 leaves your stone in Atari, but White must play elsewhere first.",
        goalText: "Play at B3 to capture White's stone at C3.",
        markers: [BoardMarker(point: BoardPoint(row: 2, col: 1), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 2, col: 1), isCorrect: true, feedback: "Ko captured! White cannot immediately retake at C3.")
        ]
    )

    // 2.16 Group Alive
    private static let lesson216GroupAlive = LearnLesson(
        id: "2.16",
        number: "2.16",
        title: "Group Alive",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 0, col: 1): .black,
            BoardPoint(row: 1, col: 0): .black,
            BoardPoint(row: 1, col: 1): .black,
            BoardPoint(row: 1, col: 2): .black,
            BoardPoint(row: 1, col: 3): .black,
            BoardPoint(row: 0, col: 3): .black,
            BoardPoint(row: 2, col: 0): .white,
            BoardPoint(row: 2, col: 1): .white,
            BoardPoint(row: 2, col: 2): .white,
            BoardPoint(row: 2, col: 3): .white,
            BoardPoint(row: 2, col: 4): .white,
            BoardPoint(row: 1, col: 4): .white
        ],
        introText: "A group with one big space of 3+ intersections can often be split into two eyes to make it unconditionally alive.",
        goalText: "Split the top space into two eyes! Play at C5 to live.",
        markers: [BoardMarker(point: BoardPoint(row: 0, col: 2), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 0, col: 2), isCorrect: true, feedback: "Alive! Black now has two separate eyes at A5 and E5? Wait—A5 and C5/E5! White can never capture this group.")
        ]
    )

    // 2.17 Two Eyes
    private static let lesson217TwoEyes = LearnLesson(
        id: "2.17",
        number: "2.17",
        title: "Two Eyes",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 0, col: 0): .black,
            BoardPoint(row: 0, col: 2): .black,
            BoardPoint(row: 0, col: 4): .black,
            BoardPoint(row: 1, col: 0): .black,
            BoardPoint(row: 1, col: 1): .black,
            BoardPoint(row: 1, col: 3): .black,
            BoardPoint(row: 1, col: 4): .black,
            BoardPoint(row: 2, col: 0): .white,
            BoardPoint(row: 2, col: 1): .white,
            BoardPoint(row: 2, col: 2): .white,
            BoardPoint(row: 2, col: 3): .white,
            BoardPoint(row: 2, col: 4): .white
        ],
        introText: "To live, you must form two separate eyes. If you only have one eye, the opponent can eventually surround and capture you.",
        goalText: "Play at C4 to complete your second eye and make the group alive.",
        markers: [BoardMarker(point: BoardPoint(row: 1, col: 2), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(point: BoardPoint(row: 1, col: 2), isCorrect: true, feedback: "Two eyes! Your group is 100% alive.")
        ]
    )

    // 2.18 Capture Group
    private static let lesson218CaptureGroup = LearnLesson(
        id: "2.18",
        number: "2.18",
        title: "Capture Group",
        boardSize: 5,
        initialStones: [
            BoardPoint(row: 0, col: 0): .black,
            BoardPoint(row: 0, col: 1): .white,
            BoardPoint(row: 0, col: 3): .white,
            BoardPoint(row: 0, col: 4): .black,
            BoardPoint(row: 1, col: 0): .white,
            BoardPoint(row: 1, col: 1): .white,
            BoardPoint(row: 1, col: 2): .white,
            BoardPoint(row: 1, col: 3): .white,
            BoardPoint(row: 2, col: 0): .black,
            BoardPoint(row: 2, col: 1): .black,
            BoardPoint(row: 2, col: 2): .black,
            BoardPoint(row: 2, col: 3): .black,
            BoardPoint(row: 1, col: 4): .black
        ],
        introText: "To kill an opponent's group, prevent them from making two eyes! Playing on the vital point inside their eye space stops them from living.",
        goalText: "Play at C5 to destroy White's eye space. If White responds, you'll be ready to finish the capture.",
        markers: [BoardMarker(point: BoardPoint(row: 0, col: 2), kind: .highlight)],
        solutionTree: [
            LearnMoveNode(
                point: BoardPoint(row: 0, col: 2),
                isCorrect: true,
                feedback: "Vital point! White only has one eye left and cannot live."
            )
        ]
    )
}
