import Foundation

enum AIDifficulty: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case beginner = "Beginner"
    case intermediate = "Intermediate"
    case strong = "Strong"
    case pro = "Pro"

    var id: String { rawValue }

    var maxVisits: Int {
        switch self {
        case .beginner: 8
        case .intermediate: 40
        case .strong: 180
        case .pro: 600
        }
    }

    var subtitle: String {
        switch self {
        case .beginner: "Casual"
        case .intermediate: "Club"
        case .strong: "Dan"
        case .pro: "Master"
        }
    }
}
