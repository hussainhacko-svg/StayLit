import Foundation
import StayLitCore

/// Fake system wake observer for deterministic timer scheduler tests.
@MainActor
final class FakeSystemWakeObserver: SystemWakeObserving {
    private(set) var isObserving = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private var onWake: (@MainActor () -> Void)?

    func startObserving(onWake: @escaping @MainActor () -> Void) {
        isObserving = true
        startCount += 1
        self.onWake = onWake
    }

    func stopObserving() {
        isObserving = false
        stopCount += 1
        onWake = nil
    }

    func simulateWake() {
        onWake?()
    }
}
