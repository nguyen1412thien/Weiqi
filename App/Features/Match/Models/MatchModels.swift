import Foundation

enum BoardSize: Int, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case nine = 9
    case thirteen = 13
    case nineteen = 19

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .nine: "9×9"
        case .thirteen: "13×13"
        case .nineteen: "19×19"
        }
    }

    var subtitle: String {
        switch self {
        case .nine: "Quick (~10m)"
        case .thirteen: "Medium"
        case .nineteen: "Standard"
        }
    }

    var starPoints: [BoardPoint] {
        switch self {
        case .nine:
            [
                BoardPoint(row: 2, col: 2),
                BoardPoint(row: 2, col: 6),
                BoardPoint(row: 4, col: 4),
                BoardPoint(row: 6, col: 2),
                BoardPoint(row: 6, col: 6)
            ]
        case .thirteen:
            [
                BoardPoint(row: 3, col: 3),
                BoardPoint(row: 3, col: 9),
                BoardPoint(row: 6, col: 6),
                BoardPoint(row: 9, col: 3),
                BoardPoint(row: 9, col: 9)
            ]
        case .nineteen:
            [
                BoardPoint(row: 3, col: 3),
                BoardPoint(row: 3, col: 9),
                BoardPoint(row: 3, col: 15),
                BoardPoint(row: 9, col: 3),
                BoardPoint(row: 9, col: 9),
                BoardPoint(row: 9, col: 15),
                BoardPoint(row: 15, col: 3),
                BoardPoint(row: 15, col: 9),
                BoardPoint(row: 15, col: 15)
            ]
        }
    }
}

enum BoardMaterial: String, CaseIterable, Identifiable, Sendable {
    case kaya = "Kaya Wood"
    case minimal = "Light Wood"
    case slate = "Slate Stone"

    var id: String { rawValue }
}

enum Ruleset: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case japanese = "Japanese Rules"
    case chinese = "Chinese Rules"

    var id: String { rawValue }

    var defaultKomi: Double {
        switch self {
        case .japanese: 6.5
        case .chinese: 7.5
        }
    }
}

enum StoneColor: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case black
    case white

    var id: String { rawValue }

    var opposite: StoneColor {
        switch self {
        case .black: .white
        case .white: .black
        }
    }

    var displayName: String {
        switch self {
        case .black: "Black"
        case .white: "White"
        }
    }
}

struct BoardPoint: Hashable, Sendable {
    let row: Int
    let col: Int

    private static let columnLetters = Array("ABCDEFGHJKLMNOPQRST")

    static func columnLabel(for col: Int) -> String {
        guard col >= 0, col < columnLetters.count else { return "?" }
        return String(columnLetters[col])
    }

    func coordinateLabel(boardSize: Int) -> String {
        let colString = Self.columnLabel(for: col)
        let rowNumber = boardSize - row
        return "\(colString)\(rowNumber)"
    }
}

struct MoveRecord: Identifiable, Hashable, Sendable {
    let id: UUID
    let number: Int
    let color: StoneColor
    let point: BoardPoint?

    init(id: UUID = UUID(), number: Int, color: StoneColor, point: BoardPoint?) {
        self.id = id
        self.number = number
        self.color = color
        self.point = point
    }

    func notation(boardSize: Int) -> String {
        point?.coordinateLabel(boardSize: boardSize) ?? "Pass"
    }
}

enum GameMode: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case ai = "vs AI"
    case localTwoPlayer = "2P Local"
    case onlineOGS = "PvP (OGS)"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .ai: "Play vs bot"
        case .localTwoPlayer: "Same Mac"
        case .onlineOGS: "online-go.com"
        }
    }

    var systemImage: String {
        switch self {
        case .ai: "cpu"
        case .localTwoPlayer: "person.2"
        case .onlineOGS: "globe"
        }
    }
}

struct MatchConfiguration: Equatable, Hashable, Codable, Sendable {
    var id: UUID = UUID()
    var boardSize: BoardSize = .nine
    var ruleset: Ruleset = .japanese
    var komi: Double = 6.5
    var gameMode: GameMode = .ai
    var ogsGameId: Int? = nil
    var aiDifficulty: AIDifficulty = .intermediate
    var playerColor: StoneColor = .black
}

enum InspectorTab: String, CaseIterable, Identifiable, Sendable {
    case match = "Match"
    case chat = "Chat"

    var id: String { rawValue }
}

struct ChatMessage: Identifiable, Hashable, Sendable {
    let id: UUID
    let sender: StoneColor
    let senderName: String?
    let text: String
    let timestamp: Date?

    init(id: UUID = UUID(), sender: StoneColor, senderName: String? = nil, text: String, timestamp: Date? = Date()) {
        self.id = id
        self.sender = sender
        self.senderName = senderName
        self.text = text
        self.timestamp = timestamp
    }
}
