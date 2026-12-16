import Foundation

struct OGSUser: Identifiable, Codable, Hashable, Sendable {
    let id: Int
    let username: String
    let ranking: Double?
}

struct OGSChallenge: Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
    let username: String
    let userId: Int?
    let width: Int
    let height: Int
    let ranked: Bool
    let rules: String
    let komi: Double?

    var boardLabel: String {
        "\(width)×\(height)"
    }
}

struct OGSChallengeInvitation: Equatable, Sendable {
    let id: Int
    let notificationId: String?
    let gameId: Int?
    let challengerName: String
    var rematchGameId: Int?
}

struct OGSPrivateMessage: Identifiable, Equatable, Sendable {
    let id: String
    let text: String
    let sentAt: Date
    let isOutgoing: Bool
}

struct OGSFriendInvitation: Identifiable, Equatable, Sendable {
    let playerId: Int
    let username: String
    var notificationId: String?

    var id: Int { playerId }
}

enum OGSSpeedPreset: String, CaseIterable, Identifiable, Sendable {
    case blitz = "Blitz"
    case live = "Live"
    case longLive = "Long Live"
    case correspondence = "Correspondence"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .blitz: "30s + 5×10s"
        case .live: "5m + 5×30s"
        case .longLive: "20m + 5×30s"
        case .correspondence: "3d + 1d/move"
        }
    }

    var automatchSpeed: String {
        switch self {
        case .blitz: "blitz"
        case .live, .longLive: "live"
        case .correspondence: "correspondence"
        }
    }

    var timeControlName: String {
        switch self {
        case .blitz, .live, .longLive: "byoyomi"
        case .correspondence: "fischer"
        }
    }

    var timeControlParameters: [String: Any] {
        switch self {
        case .blitz:
            return [
                "system": "byoyomi",
                "main_time": 30,
                "period_time": 10,
                "periods": 5,
                "speed": "blitz"
            ]
        case .live:
            return [
                "system": "byoyomi",
                "main_time": 300,
                "period_time": 30,
                "periods": 5,
                "speed": "live"
            ]
        case .longLive:
            return [
                "system": "byoyomi",
                "main_time": 1200,
                "period_time": 30,
                "periods": 5,
                "speed": "live"
            ]
        case .correspondence:
            return [
                "system": "fischer",
                "initial_time": 259_200,
                "time_increment": 86_400,
                "max_time": 604_800,
                "speed": "correspondence"
            ]
        }
    }
}

enum OGSRuleset: String, CaseIterable, Identifiable, Sendable {
    case japanese = "japanese"
    case chinese = "chinese"
    case aga = "aga"
    case korean = "korean"
    case nz = "nz"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .japanese: "Japanese"
        case .chinese: "Chinese"
        case .aga: "AGA"
        case .korean: "Korean"
        case .nz: "New Zealand"
        }
    }
}

enum OGSChallengerColor: String, CaseIterable, Identifiable, Sendable {
    case automatic = "automatic"
    case black = "black"
    case white = "white"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .automatic: "Automatic"
        case .black: "Black"
        case .white: "White"
        }
    }
}

struct OGSChallengeOptions: Equatable, Sendable {
    var name: String = "Weiqi Match"
    var boardSize: BoardSize = .nine
    var ruleset: OGSRuleset = .japanese
    var speed: OGSSpeedPreset = .live
    var komi: Double? = nil
    var handicap: Int = 0
    var challengerColor: OGSChallengerColor = .automatic
    var ranked: Bool = false
    var isPrivate: Bool = false
}

struct OGSGameDataSnapshot: Sendable {
    let gameId: Int
    let width: Int
    let height: Int
    let initialPlayer: StoneColor
    let initialStones: [BoardPoint: StoneColor]
    let moves: [(Int, Int)]
    let rules: String?
    let komi: Double?
    let currentPlayerColor: StoneColor?
}

enum OGSGamePhase: String, Equatable, Sendable {
    case play
    case stoneRemoval = "stone removal"
    case finished
}

struct OGSGameSummary: Identifiable, Equatable, Sendable {
    enum Result: String, Sendable {
        case won = "Won"
        case lost = "Lost"
        case draw = "Draw"
    }

    let id: Int
    let name: String
    let width: Int
    let height: Int
    let blackUsername: String
    let whiteUsername: String
    let outcome: String?
    var endedAt: Date?
    var playerResult: Result?

    var boardLabel: String { "\(width)×\(height)" }
    var isFinished: Bool { endedAt != nil || outcome?.isEmpty == false }
    var resultLabel: String {
        [playerResult?.rawValue, outcome].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

struct OGSPlayerProfile: Identifiable, Equatable, Sendable {
    let id: Int
    let username: String
    let ranking: Double?
    let rating: Double?
    let deviation: Double?
    let country: String?

    var rankLabel: String? {
        if let deviation, deviation >= 160 { return "Provisional" }
        guard let ranking, ranking.isFinite else { return nil }
        if ranking > 900 { return "\(Int(ranking - 1036))p" }
        if ranking < -900 { return "Provisional" }
        return ranking >= 30 ? "\(Int((ranking - 29).rounded(.down)))d" : "\(Int((30 - ranking).rounded(.up)))k"
    }
}

enum OGSCommunityKind: String, CaseIterable, Identifiable, Sendable {
    case tournaments = "Tournaments"
    case ladders = "Ladders"
    case groups = "Groups"

    var id: String { rawValue }

    var endpoint: String {
        switch self {
        case .tournaments: "api/v1/tournaments/"
        case .ladders: "api/v1/ladders/"
        case .groups: "api/v1/groups/"
        }
    }

    var pagePath: String {
        switch self {
        case .tournaments: "tournament"
        case .ladders: "ladder"
        case .groups: "group"
        }
    }
}

struct OGSCommunityItem: Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
    let url: URL
}

struct OGSLobbyChatMessage: Identifiable, Equatable, Sendable {
    let id: UUID
    let messageId: String?
    let username: String
    let body: String
    let timestamp: Date

    init(id: UUID = UUID(), messageId: String? = nil, username: String, body: String, timestamp: Date = Date()) {
        self.id = id
        self.messageId = messageId
        self.username = username
        self.body = body
        self.timestamp = timestamp
    }
}

enum OGSConnectionState: Equatable, Sendable {
    case disconnected
    case connecting
    case connected
    case error(String)

    var label: String {
        switch self {
        case .disconnected: "Disconnected"
        case .connecting: "Connecting…"
        case .connected: "Connected to OGS"
        case .error(let message): "Error: \(message)"
        }
    }
}

enum OGSError: LocalizedError, Sendable {
    case invalidCredentials
    case invalidResponse
    case serverError(Int)
    case challengeUnavailable
    case requestRejected(String)
    case notConnected

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: "Invalid OGS username or password."
        case .invalidResponse: "Unexpected response from OGS."
        case .serverError(let code): "OGS server returned status \(code)."
        case .challengeUnavailable: "This challenge is no longer available."
        case .requestRejected(let detail): detail
        case .notConnected: "Not connected to OGS."
        }
    }
}
