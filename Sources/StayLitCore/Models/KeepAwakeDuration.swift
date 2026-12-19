import Foundation

/// Duration options for manually activating StayLit.
public enum KeepAwakeDuration: Sendable, Equatable, Hashable {
    /// Stay awake for the specified number of minutes.
    case minutes(Int)

    /// Stay awake until manually stopped or paused by Battery Guard.
    case indefinite

    /// Standard quick timer presets shown in the menu-bar panel.
    public static let quickPresets: [KeepAwakeDuration] = [
        .minutes(15),
        .minutes(30),
        .minutes(60),
        .minutes(120),
        .indefinite
    ]

    /// Duration in seconds, or `nil` for `.indefinite`.
    public var timeInterval: TimeInterval? {
        switch self {
        case .minutes(let minutes):
            return TimeInterval(minutes) * 60
        case .indefinite:
            return nil
        }
    }
}
