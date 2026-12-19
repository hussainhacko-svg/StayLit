import Foundation
import StayLitCore

/// Fake power assertion controller that records calls without touching IOKit.
@MainActor
final class FakePowerAssertionController: PowerAssertionControlling {
    enum Event: Equatable {
        case activate(mode: SleepMode, reason: String)
        case deactivate
    }

    private(set) var activeMode: SleepMode?
    private(set) var events: [Event] = []
    var errorToThrow: (any Error)?

    func activate(mode: SleepMode, reason: String) throws {
        events.append(.activate(mode: mode, reason: reason))
        activeMode = nil
        if let errorToThrow {
            throw errorToThrow
        }
        activeMode = mode
    }

    func deactivate() {
        events.append(.deactivate)
        activeMode = nil
    }
}
