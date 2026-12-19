import Foundation

/// Abstraction over wall-clock time for deterministic testing.
public protocol StayLitClock: Sendable {
    /// Current date and time.
    var now: Date { get }
}

/// Default clock backed by the system `Date()`.
public struct SystemClock: StayLitClock {
    /// Creates a system clock.
    public init() {}

    /// Current system date and time.
    public var now: Date { Date() }
}
