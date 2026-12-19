import Foundation

/// Abstraction over OS power assertion management.
@MainActor
public protocol PowerAssertionControlling: AnyObject {
    /// Currently held assertion mode, or `nil` if no assertion is held.
    var activeMode: SleepMode? { get }

    /// Activates (or replaces) the single power assertion for the given mode and reason string.
    ///
    /// Any previously held assertion is released before the new one is created, so at most one is ever held.
    /// If this throws, no assertion is held and `activeMode` must be `nil`.
    func activate(mode: SleepMode, reason: String) throws

    /// Releases any currently held power assertion.
    func deactivate()
}
