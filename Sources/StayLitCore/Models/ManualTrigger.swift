import Foundation

/// Current state of the user's manual Keep-Awake trigger.
public enum ManualTrigger: Sendable, Equatable, Hashable {
    /// Manual Keep-Awake is off.
    case off

    /// Manual Keep-Awake stays on indefinitely until stopped.
    case indefinite

    /// Manual Keep-Awake stays on until the given expiration deadline.
    case timed(expiresAt: Date)

    /// Whether the manual trigger is currently active.
    public var isActive: Bool {
        self != .off
    }

    /// Expiration deadline for a timed trigger, or `nil` otherwise.
    public var expirationDate: Date? {
        if case .timed(let expiresAt) = self {
            return expiresAt
        }
        return nil
    }

    /// Seconds remaining until expiration relative to `now`, or `nil` if not timed.
    public func remainingTime(at now: Date) -> TimeInterval? {
        guard case .timed(let expiresAt) = self else {
            return nil
        }
        return max(0, expiresAt.timeIntervalSince(now))
    }
}
