import Foundation

/// Seeds power state once and forwards deduplicated IOPS updates to `StayLitController`.
@MainActor
public final class BatteryMonitor {
    private let powerSource: any PowerSourceObserving
    private let controller: StayLitController
    private var lastReportedState: PowerState?

    /// Whether the monitor is currently observing power source events.
    public private(set) var isRunning = false

    /// Creates a battery monitor connected to `controller`.
    public init(
        powerSource: any PowerSourceObserving = SystemPowerSourceObserver(),
        controller: StayLitController
    ) {
        self.powerSource = powerSource
        self.controller = controller
    }

    /// Begins observing power source events and seeds the current power state once.
    public func start() {
        guard !isRunning else {
            return
        }
        isRunning = true
        powerSource.startObserving { [weak self] state in
            self?.handleUpdate(state)
        }
        handleUpdate(powerSource.currentPowerState())
    }

    /// Stops observing power source events. Safe to call repeatedly.
    public func stop() {
        guard isRunning else {
            return
        }
        isRunning = false
        lastReportedState = nil
        powerSource.stopObserving()
    }

    /// Ignores failed reads (`nil`) so the last known state, and any Battery Guard pause, stays in effect.
    private func handleUpdate(_ state: PowerState?) {
        guard let state, state != lastReportedState else {
            return
        }
        lastReportedState = state
        controller.updatePowerState(state)
    }
}
