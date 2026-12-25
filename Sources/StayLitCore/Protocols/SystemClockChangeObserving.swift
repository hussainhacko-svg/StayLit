import Foundation

/// Abstraction over observing changes to the system's wall clock.
@MainActor
public protocol SystemClockChangeObserving: AnyObject {
    /// Begins delivering callbacks whenever the system clock is changed.
    func startObserving(onClockChange: @escaping @MainActor () -> Void)

    /// Stops delivering clock change callbacks.
    func stopObserving()
}
