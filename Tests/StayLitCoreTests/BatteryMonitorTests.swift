import Foundation
import Testing
@testable import StayLitCore

@MainActor
@Suite("BatteryMonitor")
struct BatteryMonitorTests {
    @Test("Start seeds initial power state once and is idempotent")
    func startSeedsInitialPowerStateAndIsIdempotent() {
        let source = FakePowerSourceObserver(state: PowerState(isOnACPower: false, batteryPercentage: 15))
        let power = FakePowerAssertionController()
        let controller = StayLitController(
            engine: StayLitEngine(
                batteryGuard: BatteryGuardConfig(isEnabled: true, pauseOnBatteryPower: false, minimumBatteryPercentage: 20)
            ),
            powerController: power,
            timerScheduler: FakeTimerScheduler(),
            clock: FakeClock()
        )
        let monitor = BatteryMonitor(powerSource: source, controller: controller)

        monitor.start()
        monitor.start()
        controller.startManual(duration: .indefinite)

        #expect(monitor.isRunning)
        #expect(source.isObserving)
        #expect(source.startCount == 1)
        #expect(controller.effectiveState.isPausedByBatteryGuard)
        #expect(power.activeMode == nil)
    }

    @Test("Pauses on low battery, recovers on AC, and deduplicates identical updates")
    func pausesRecoversAndDeduplicates() {
        let source = FakePowerSourceObserver(state: PowerState(isOnACPower: true, batteryPercentage: 80))
        let power = FakePowerAssertionController()
        let controller = StayLitController(
            engine: StayLitEngine(
                batteryGuard: BatteryGuardConfig(isEnabled: true, pauseOnBatteryPower: false, minimumBatteryPercentage: 20)
            ),
            powerController: power,
            timerScheduler: FakeTimerScheduler(),
            clock: FakeClock()
        )
        let monitor = BatteryMonitor(powerSource: source, controller: controller)
        var notifications = 0
        controller.onStateChange = { _ in notifications += 1 }

        monitor.start()
        controller.startManual(duration: .indefinite)
        #expect(power.activeMode == .displayAndSystem)
        #expect(notifications == 1)

        // Duplicate identical updates do not trigger redundant notifications.
        source.simulateChange(PowerState(isOnACPower: true, batteryPercentage: 80))
        #expect(notifications == 1)

        source.simulateChange(PowerState(isOnACPower: false, batteryPercentage: 18))
        #expect(power.activeMode == nil)
        #expect(controller.effectiveState.isPausedByBatteryGuard)
        #expect(notifications == 2)

        source.simulateChange(PowerState(isOnACPower: true, batteryPercentage: 18))
        #expect(power.activeMode == .displayAndSystem)
        #expect(controller.effectiveState.isActive)
        #expect(notifications == 3)
    }

    @Test("Stop unsubscribes from power source updates and is idempotent")
    func stopUnsubscribes() {
        let source = FakePowerSourceObserver(state: PowerState(isOnACPower: true, batteryPercentage: 80))
        let power = FakePowerAssertionController()
        let controller = StayLitController(
            engine: StayLitEngine(
                batteryGuard: BatteryGuardConfig(isEnabled: true, pauseOnBatteryPower: true, minimumBatteryPercentage: nil)
            ),
            powerController: power,
            timerScheduler: FakeTimerScheduler(),
            clock: FakeClock()
        )
        let monitor = BatteryMonitor(powerSource: source, controller: controller)

        monitor.start()
        controller.startManual(duration: .indefinite)
        monitor.stop()
        monitor.stop()

        #expect(!monitor.isRunning)
        #expect(!source.isObserving)
        #expect(source.stopCount == 1)

        source.simulateChange(PowerState(isOnACPower: false, batteryPercentage: 50))
        #expect(power.activeMode == .displayAndSystem)
    }

    @Test("A failed read keeps the last known state and does not lift a Battery Guard pause")
    func failedReadKeepsLastKnownState() {
        let lowBattery = PowerState(isOnACPower: false, batteryPercentage: 10)
        let source = FakePowerSourceObserver(state: lowBattery)
        let power = FakePowerAssertionController()
        let controller = StayLitController(
            engine: StayLitEngine(batteryGuard: BatteryGuardConfig(minimumBatteryPercentage: 20)),
            powerController: power,
            timerScheduler: FakeTimerScheduler(),
            clock: FakeClock()
        )
        let monitor = BatteryMonitor(powerSource: source, controller: controller)
        monitor.start()
        controller.startManual(duration: .indefinite)
        #expect(controller.effectiveState.isPausedByBatteryGuard)

        source.simulateChange(nil)
        #expect(controller.engine.powerState == lowBattery)
        #expect(controller.effectiveState.isPausedByBatteryGuard)
        #expect(power.activeMode == nil)

        source.simulateChange(PowerState(isOnACPower: true, batteryPercentage: 10))
        #expect(power.activeMode == .displayAndSystem)
    }
}
