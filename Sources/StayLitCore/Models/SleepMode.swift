import Foundation

/// Controls which sleep behaviors StayLit prevents while active.
public enum SleepMode: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    /// Prevents both display sleep and system idle sleep (`kIOPMAssertionTypeNoDisplaySleep`).
    case displayAndSystem

    /// Prevents system idle sleep while allowing the display to sleep (`kIOPMAssertionTypeNoIdleSleep`).
    case systemOnly

    /// Returns the stronger of two sleep modes, preferring `.displayAndSystem`.
    public static func strongest(_ lhs: SleepMode, _ rhs: SleepMode) -> SleepMode {
        if lhs == .displayAndSystem || rhs == .displayAndSystem {
            return .displayAndSystem
        }
        return .systemOnly
    }
}
