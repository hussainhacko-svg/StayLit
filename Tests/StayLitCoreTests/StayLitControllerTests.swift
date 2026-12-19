import Foundation
import Testing
@testable import StayLitCore

@MainActor
@Suite("StayLitController")
struct StayLitControllerTests {
    private struct SampleError: LocalizedError {
        let errorDescription: String? = "Assertion denied"
    }

    private func makeController(
        engine: StayLitEngine = StayLitEngine(),
        clock: FakeClock = FakeClock(),
        power: FakePowerAssertionController = FakePowerAssertionController(),
        timer: FakeTimerScheduler = FakeTimerScheduler()
    ) -> (StayLitController, FakeClock, FakePowerAssertionController, FakeTimerScheduler) {
        let controller = StayLitController(
            engine: engine,
            powerController: power,
            timerScheduler: timer,
            clock: clock
        )
        return (controller, clock, power, timer)
    }

    @Test("Activates once and avoids assertion churn on unrelated events")
    func zeroAssertionChurnOnUnrelatedEvents() {
        let xcode = AppRule(bundleIdentifier: "com.apple.dt.Xcode", displayName: "Xcode")
        let docker = AppRule(bundleIdentifier: "com.docker.docker", displayName: "Docker")
        let (controller, _, power, _) = makeController(engine: StayLitEngine(appRules: [xcode, docker]))

        var stateChanges: [EffectiveState] = []
        controller.onStateChange = { stateChanges.append($0) }

        controller.appDidLaunch(RunningApp(bundleIdentifier: xcode.bundleIdentifier, processIdentifier: 1))
        #expect(power.events == [.activate(mode: .displayAndSystem, reason: "StayLit: Watching Xcode")])
        #expect(stateChanges.count == 1)

        // Unrelated app and harmless battery change must not touch the power assertion or fire onStateChange.
        controller.appDidLaunch(RunningApp(bundleIdentifier: "com.example.notes", processIdentifier: 1))
        controller.updatePowerState(PowerState(isOnACPower: false, batteryPercentage: 80))
        controller.updatePowerState(PowerState(isOnACPower: false, batteryPercentage: 75))
        #expect(power.events.count == 1)
        #expect(stateChanges.count == 1)

        // Second watched app with same sleep mode updates EffectiveState but does not churn assertion.
        controller.appDidLaunch(RunningApp(bundleIdentifier: docker.bundleIdentifier, processIdentifier: 1))
        #expect(power.events.count == 1)
        #expect(stateChanges.count == 2)
    }

    @Test("Power and running-app changes notify observers even when effective state is unchanged")
    func observedInputChangesNotifyWithoutStateChange() {
        let (controller, _, power, _) = makeController()
        let app = RunningApp(bundleIdentifier: "com.example.notes", processIdentifier: 1)
        let battery = PowerState(isOnACPower: false, batteryPercentage: 80)
        var inputChanges = 0
        var stateChanges = 0
        controller.onObservedInputsChange = { inputChanges += 1 }
        controller.onStateChange = { _ in stateChanges += 1 }

        controller.updatePowerState(battery)
        controller.updatePowerState(battery)
        #expect(inputChanges == 1)

        controller.appDidLaunch(app)
        controller.appDidLaunch(app)
        #expect(inputChanges == 2)
        controller.appDidTerminate(app)
        controller.setRunningApps([app])
        #expect(inputChanges == 4)
        #expect(stateChanges == 0)
        #expect(power.events.isEmpty)

        controller.shutdown()
        controller.appDidTerminate(app)
        #expect(inputChanges == 4)
    }

    @Test("Switching sleep mode while active replaces assertion cleanly")
    func switchingSleepModeReplacesAssertion() {
        let (controller, _, power, _) = makeController()
        controller.startManual(duration: .indefinite)
        controller.setSleepMode(.systemOnly)

        #expect(power.activeMode == .systemOnly)
        #expect(power.events == [
            .activate(mode: .displayAndSystem, reason: "StayLit: Manual keep-awake"),
            .activate(mode: .systemOnly, reason: "StayLit: Manual keep-awake")
        ])
    }

    @Test("One-shot timer schedules, expires to deactivate, and cancels on manual stop")
    func oneShotTimerLifecycle() {
        let (controller, clock, power, timer) = makeController()
        let start = clock.now
        let expectedDeadline = start.addingTimeInterval(15 * 60)

        controller.startManual(duration: .minutes(15))
        #expect(timer.pendingDeadline == expectedDeadline)
        #expect(timer.scheduledDeadlines == [expectedDeadline])
        #expect(power.activeMode == .displayAndSystem)

        // Early stop cancels timer and releases assertion.
        controller.stopManual()
        #expect(timer.pendingDeadline == nil)
        #expect(timer.cancelCount == 1)
        #expect(power.activeMode == nil)
        #expect(controller.effectiveState == .idle)

        // Restart and let timer expire naturally.
        controller.startManual(duration: .minutes(15))
        clock.advance(by: 15 * 60)
        timer.fire()
        #expect(power.activeMode == nil)
        #expect(controller.effectiveState == .idle)
    }

    @Test("Battery Guard pause deactivates, resumes on recovery, and stays idle if timer expired while paused")
    func batteryGuardPauseAndRecovery() {
        let (controller, clock, power, timer) = makeController(
            engine: StayLitEngine(
                batteryGuard: BatteryGuardConfig(isEnabled: true, pauseOnBatteryPower: false, minimumBatteryPercentage: 20),
                powerState: PowerState(isOnACPower: true, batteryPercentage: 50)
            )
        )

        controller.startManual(duration: .minutes(30))
        #expect(power.activeMode == .displayAndSystem)

        // Drop to threshold while unplugged -> immediate deactivation.
        controller.updatePowerState(PowerState(isOnACPower: false, batteryPercentage: 20))
        #expect(power.activeMode == nil)
        #expect(controller.effectiveState.isPausedByBatteryGuard)

        // Plug back in before expiry -> resumes assertion.
        controller.updatePowerState(PowerState(isOnACPower: true, batteryPercentage: 20))
        #expect(power.activeMode == .displayAndSystem)
        #expect(controller.effectiveState.isActive)

        // Pause again, expire timer while paused, then plug back in -> stays idle.
        controller.updatePowerState(PowerState(isOnACPower: false, batteryPercentage: 15))
        #expect(power.activeMode == nil)
        clock.advance(by: 30 * 60)
        timer.fire()
        #expect(controller.effectiveState == .idle)

        controller.updatePowerState(PowerState(isOnACPower: true, batteryPercentage: 80))
        #expect(power.activeMode == nil)
        #expect(controller.effectiveState == .idle)
    }

    @Test("Shutdown cancels pending timer and deactivates assertion")
    func shutdownCleanup() {
        let (controller, _, power, timer) = makeController()
        controller.startManual(duration: .minutes(60))
        #expect(timer.pendingDeadline != nil)
        #expect(power.activeMode == .displayAndSystem)

        controller.shutdown()
        #expect(timer.pendingDeadline == nil)
        #expect(timer.cancelCount == 1)
        #expect(power.activeMode == nil)
    }

    @Test("Records lastAssertionError when activate throws and clears on deactivation")
    func assertionErrorHandling() {
        let (controller, _, power, _) = makeController()
        power.errorToThrow = SampleError()

        controller.startManual(duration: .indefinite)
        #expect(controller.lastAssertionError == "Assertion denied")
        #expect(power.activeMode == nil)

        power.errorToThrow = nil
        controller.stopManual()
        #expect(controller.lastAssertionError == nil)
    }

    @Test("Failed activation notifies with the error, and a successful retry notifies again")
    func assertionFailureIsObservable() {
        let (controller, _, power, _) = makeController()
        var errors: [String?] = []
        controller.onStateChange = { [unowned controller] _ in errors.append(controller.lastAssertionError) }

        power.errorToThrow = SampleError()
        controller.startManual(duration: .indefinite)
        #expect(controller.effectiveState.isActive)
        #expect(controller.heldAssertionMode == nil)
        #expect(errors == ["Assertion denied"])

        // Repeating the same failure must not notify again.
        controller.updatePowerState(PowerState(isOnACPower: true, batteryPercentage: 80))
        #expect(errors.count == 1)

        // The next event retries; effectiveState is unchanged but the cleared error is still reported.
        power.errorToThrow = nil
        controller.updatePowerState(PowerState(isOnACPower: true, batteryPercentage: 81))
        #expect(controller.heldAssertionMode == .displayAndSystem)
        #expect(errors == ["Assertion denied", nil])
    }

    @Test("Failed mode switch holds no assertion, and switching back recovers and clears the error")
    func failedModeSwitchRecovers() {
        let (controller, _, power, _) = makeController()
        controller.startManual(duration: .indefinite)

        power.errorToThrow = SampleError()
        controller.setSleepMode(.systemOnly)
        #expect(controller.heldAssertionMode == nil)
        #expect(controller.lastAssertionError == "Assertion denied")

        power.errorToThrow = nil
        controller.setSleepMode(.displayAndSystem)
        #expect(controller.heldAssertionMode == .displayAndSystem)
        #expect(controller.lastAssertionError == nil)
    }

    @Test("Events after shutdown never reacquire an assertion or reschedule a timer")
    func shutdownIsPermanent() {
        let (controller, _, power, timer) = makeController()
        controller.startManual(duration: .minutes(15))
        var stateChanges: [EffectiveState] = []
        controller.onStateChange = { stateChanges.append($0) }

        controller.shutdown()
        #expect(controller.effectiveState == .idle)
        #expect(stateChanges == [.idle])

        controller.appDidLaunch(RunningApp(bundleIdentifier: "com.example.notes", processIdentifier: 1))
        controller.startManual(duration: .minutes(30))
        controller.shutdown()
        #expect(power.activeMode == nil)
        #expect(timer.pendingDeadline == nil)
        #expect(timer.scheduledDeadlines.count == 1)
        #expect(controller.effectiveState == .idle)
        #expect(stateChanges == [.idle])
    }

    @Test("Assertion stays held until the last instance of a watched app quits")
    func assertionHeldUntilLastInstanceQuits() {
        let rule = AppRule(bundleIdentifier: "com.apple.dt.Xcode", displayName: "Xcode")
        let first = RunningApp(bundleIdentifier: rule.bundleIdentifier, processIdentifier: 10)
        let second = RunningApp(bundleIdentifier: rule.bundleIdentifier, processIdentifier: 11)
        let (controller, _, power, _) = makeController(engine: StayLitEngine(appRules: [rule]))

        controller.setRunningApps([first, second])
        controller.appDidTerminate(first)
        #expect(power.activeMode == .displayAndSystem)
        #expect(power.events.count == 1)

        controller.appDidTerminate(second)
        #expect(power.activeMode == nil)
    }
}
