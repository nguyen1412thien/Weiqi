import Foundation

enum LearnMarkerKind: Hashable, Sendable {
    case circle
    case triangle
    case cross
    case libertyDot
    case label(String)
    case territoryBlack
    case territoryWhite
    case highlight
}

struct BoardMarker: Identifiable, Hashable, Sendable {
    let id = UUID()
    let point: BoardPoint
    let kind: LearnMarkerKind

    static func == (lhs: BoardMarker, rhs: BoardMarker) -> Bool {
        lhs.point == rhs.point && lhs.kind == rhs.kind
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(point)
        hasher.combine(kind)
    }
}

struct LearnMoveNode: Sendable {
    let point: BoardPoint?
    let isCorrect: Bool
    let feedback: String
    let opponentReply: BoardPoint?
    let nextNodes: [LearnMoveNode]
    let markersOverride: [BoardMarker]?

    init(
        point: BoardPoint?,
        isCorrect: Bool,
        feedback: String,
        opponentReply: BoardPoint? = nil,
        nextNodes: [LearnMoveNode] = [],
        markersOverride: [BoardMarker]? = nil
    ) {
        self.point = point
        self.isCorrect = isCorrect
        self.feedback = feedback
        self.opponentReply = opponentReply
        self.nextNodes = nextNodes
        self.markersOverride = markersOverride
    }
}

struct LearnLesson: Identifiable, Hashable, Sendable {
    let id: String
    let number: String
    let title: String
    let boardSize: Int
    let playerColor: StoneColor
    let initialTurn: StoneColor
    let initialStones: [BoardPoint: StoneColor]
    let introText: String
    let goalText: String
    let allowPass: Bool
    let markers: [BoardMarker]
    let solutionTree: [LearnMoveNode]
    let wrongMoveFeedback: String

    init(
        id: String,
        number: String,
        title: String,
        boardSize: Int = 5,
        playerColor: StoneColor = .black,
        initialTurn: StoneColor = .black,
        initialStones: [BoardPoint: StoneColor] = [:],
        introText: String,
        goalText: String,
        allowPass: Bool = false,
        markers: [BoardMarker] = [],
        solutionTree: [LearnMoveNode],
        wrongMoveFeedback: String = "Not quite. Try looking at the liberties and stone connections, or use Hint."
    ) {
        self.id = id
        self.number = number
        self.title = title
        self.boardSize = boardSize
        self.playerColor = playerColor
        self.initialTurn = initialTurn
        self.initialStones = initialStones
        self.introText = introText
        self.goalText = goalText
        self.allowPass = allowPass
        self.markers = markers
        self.solutionTree = solutionTree
        self.wrongMoveFeedback = wrongMoveFeedback
    }

    static func == (lhs: LearnLesson, rhs: LearnLesson) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

struct LearnChapter: Identifiable, Hashable, Sendable {
    let id: String
    let number: Int
    let title: String
    let subtitle: String
    let systemImage: String
    let lessons: [LearnLesson]
}
