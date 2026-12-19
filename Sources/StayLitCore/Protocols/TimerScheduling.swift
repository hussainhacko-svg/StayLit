import Foundation

/// Abstraction over scheduling a single one-shot expiration timer.
@MainActor
public protocol TimerScheduling: AnyObject {
    /// Schedules a one-shot callback at `deadline`, replacing any previously scheduled timer.
    func schedule(at deadline: Date, handler: @escaping @MainActor () -> Void)

    /// Cancels any currently scheduled timer.
    func cancel()
}
