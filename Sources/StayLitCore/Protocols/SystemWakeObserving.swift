import Foundation

/// Abstraction over observing system wake notifications.
@MainActor
public protocol SystemWakeObserving: AnyObject {
    /// Begins delivering callbacks whenever the Mac wakes from sleep.
    func startObserving(onWake: @escaping @MainActor () -> Void)

    /// Stops delivering wake callbacks.
    func stopObserving()
}
