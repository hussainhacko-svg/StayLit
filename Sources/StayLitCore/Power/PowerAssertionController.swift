import Foundation
import IOKit.pwr_mgt
import os

/// Manages at most one active public IOKit power assertion for StayLit.
///
/// Switching modes releases the existing assertion **before** creating the new one. If creation
/// fails, no assertion is held and `activeMode` is `nil`.
@MainActor
public final class PowerAssertionController: PowerAssertionControlling {
    private struct HeldAssertion: Sendable {
        let id: UInt32
        let mode: SleepMode
    }

    private let backend: any IOPMAssertionBackend
    private let activeAssertion = OSAllocatedUnfairLock<HeldAssertion?>(initialState: nil)

    /// Mode of the currently held power assertion, or `nil` if none is held.
    public var activeMode: SleepMode? {
        activeAssertion.withLock { $0?.mode }
    }

    /// Creates a controller backed by public IOKit APIs by default.
    public init(backend: any IOPMAssertionBackend = SystemIOPMAssertionBackend()) {
        self.backend = backend
    }

    deinit {
        if let held = activeAssertion.withLock({ state -> HeldAssertion? in
            let current = state
            state = nil
            return current
        }) {
            backend.releaseAssertion(id: held.id)
        }
    }

    /// Releases any held assertion, then creates a new assertion for `mode` and `reason`.
    public func activate(mode: SleepMode, reason: String) throws {
        deactivate()
        let assertionType = Self.assertionType(for: mode)
        let id = try backend.createAssertion(type: assertionType, reason: reason)
        activeAssertion.withLock { $0 = HeldAssertion(id: id, mode: mode) }
    }

    /// Releases any currently held power assertion. Safe to call repeatedly.
    public func deactivate() {
        guard let held = activeAssertion.withLock({ state -> HeldAssertion? in
            let current = state
            state = nil
            return current
        }) else {
            return
        }
        backend.releaseAssertion(id: held.id)
    }

    private static func assertionType(for mode: SleepMode) -> String {
        switch mode {
        case .displayAndSystem:
            return kIOPMAssertionTypeNoDisplaySleep
        case .systemOnly:
            return kIOPMAssertionTypeNoIdleSleep
        }
    }
}
