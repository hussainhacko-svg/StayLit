import Foundation
import StayLitCore

/// Fake power source observer for deterministic battery monitor tests.
@MainActor
final class FakePowerSourceObserver: PowerSourceObserving {
    var state: PowerState?
    private(set) var isObserving = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private var onChange: (@MainActor (PowerState?) -> Void)?

    init(state: PowerState? = .acPower) {
        self.state = state
    }

    func currentPowerState() -> PowerState? {
        state
    }

    func startObserving(onChange: @escaping @MainActor (PowerState?) -> Void) {
        isObserving = true
        startCount += 1
        self.onChange = onChange
    }

    func stopObserving() {
        isObserving = false
        stopCount += 1
        onChange = nil
    }

    func simulateChange(_ newState: PowerState?) {
        state = newState
        onChange?(newState)
    }
}
