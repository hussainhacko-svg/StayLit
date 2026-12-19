import Foundation

/// Abstraction over reading and observing the Mac's power source state.
@MainActor
public protocol PowerSourceObserving: AnyObject {
    /// Returns the current power source snapshot, or `nil` if it could not be read.
    func currentPowerState() -> PowerState?

    /// Begins delivering power source change events. Delivers `nil` when the new state could not be read.
    func startObserving(onChange: @escaping @MainActor (PowerState?) -> Void)

    /// Stops delivering power source change events.
    func stopObserving()
}
