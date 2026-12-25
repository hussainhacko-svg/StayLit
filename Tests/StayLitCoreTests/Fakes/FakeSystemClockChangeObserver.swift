import Foundation
import StayLitCore

/// Fake clock change observer for deterministic timer scheduler tests.
@MainActor
final class FakeSystemClockChangeObserver: SystemClockChangeObserving {
    private(set) var isObserving = false
    private var onClockChange: (@MainActor () -> Void)?

    func startObserving(onClockChange: @escaping @MainActor () -> Void) {
        isObserving = true
        self.onClockChange = onClockChange
    }

    func stopObserving() {
        isObserving = false
        onClockChange = nil
    }

    func simulateClockChange() {
        onClockChange?()
    }
}
