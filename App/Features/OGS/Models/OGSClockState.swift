import Foundation

struct OGSClockState: Equatable, Sendable {
    struct Player: Equatable, Sendable {
        let mainTime: TimeInterval
        let overtime: Overtime?
    }

    enum Overtime: Equatable, Sendable {
        case byoYomi(periods: Int, periodDuration: TimeInterval, timeLeft: TimeInterval)
        case canadian(moves: Int, timeLeft: TimeInterval)
    }

    struct Reading: Equatable, Sendable {
        let mainTime: TimeInterval
        let overtime: Overtime?
        let isRunning: Bool

        var secondsRemaining: Int {
            if mainTime > 0 { return Self.displaySeconds(mainTime) }
            switch overtime {
            case let .byoYomi(_, _, time), let .canadian(_, time): return Self.displaySeconds(time)
            case nil: return 0
            }
        }

        var subtitle: String {
            let main = Self.formatted(mainTime)
            let extra: String
            switch overtime {
            case let .byoYomi(periods, _, time) where periods > 0:
                let periodLabel = periods == 1 ? "SD" : "\(periods)"
                extra = "\(Self.formatted(time)) (\(periodLabel))"
            case let .canadian(moves, time):
                extra = "\(Self.formatted(time)) / \(moves)"
            default:
                return main
            }
            return mainTime > 0 ? "\(main) + \(extra)" : extra
        }

        private static func displaySeconds(_ seconds: TimeInterval) -> Int {
            Int(max(0, seconds - 0.001).rounded(.up))
        }

        private static func formatted(_ seconds: TimeInterval) -> String {
            let remaining = displaySeconds(seconds)
            if remaining >= 3_600 {
                return String(format: "%dh %02dm", remaining / 3_600, remaining % 3_600 / 60)
            }
            return String(format: "%d:%02d", remaining / 60, remaining % 60)
        }
    }

    let black: Player
    let white: Player
    let currentPlayerId: Int?
    let blackPlayerId: Int?
    let whitePlayerId: Int?
    let turnStartedAt: Date?
    let receivedAt: Date
    let pausedAt: Date?
    let startMode: Bool

    var currentColor: StoneColor? {
        guard let currentPlayerId, currentPlayerId > 0 else { return nil }
        if currentPlayerId == blackPlayerId { return .black }
        if currentPlayerId == whitePlayerId { return .white }
        return nil
    }

    func reading(
        for color: StoneColor, at now: Date, serverTimeOffset: TimeInterval,
        isPlaying: Bool, fallbackTurn: StoneColor
    ) -> Reading {
        let player = color == .black ? black : white
        let isActive = isPlaying && !startMode && (currentColor ?? fallbackTurn) == color
        let elapsed: TimeInterval
        if !isActive {
            elapsed = 0
        } else if let turnStartedAt {
            let end = pausedAt ?? now.addingTimeInterval(serverTimeOffset)
            elapsed = max(0, end.timeIntervalSince(turnStartedAt))
        } else {
            elapsed = pausedAt == nil ? max(0, now.timeIntervalSince(receivedAt)) : 0
        }

        let main = max(0, player.mainTime - elapsed)
        let overtimeUsed = max(0, elapsed - player.mainTime)
        let overtime: Overtime?
        switch player.overtime {
        case let .byoYomi(periods, duration, _):
            let expired = min(periods, Int(overtimeUsed / duration))
            overtime = .byoYomi(
                periods: periods - expired,
                periodDuration: duration,
                timeLeft: periods > expired ? duration - overtimeUsed.truncatingRemainder(dividingBy: duration) : 0
            )
        case let .canadian(moves, time):
            overtime = .canadian(moves: moves, timeLeft: max(0, time - overtimeUsed))
        case nil:
            overtime = nil
        }
        return Reading(mainTime: main, overtime: overtime, isRunning: isActive && pausedAt == nil)
    }
}
