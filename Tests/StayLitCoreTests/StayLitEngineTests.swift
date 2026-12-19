import Foundation
import Testing
@testable import StayLitCore

@Suite("StayLitEngine")
struct StayLitEngineTests {
    private let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
    private let xcodeRule = AppRule(bundleIdentifier: "com.apple.dt.Xcode", displayName: "Xcode")
    private let dockerRule = AppRule(bundleIdentifier: "com.docker.docker", displayName: "Docker")

    @Test("Defaults to idle state")
    func defaultsToIdle() {
        let engine = StayLitEngine()
        #expect(engine.evaluate(at: baseDate) == .idle)
        #expect(engine.sleepMode == .displayAndSystem)
        #expect(engine.manualTrigger == .off)
    }

    @Test("Manual indefinite activation and stop")
    func manualIndefiniteStartAndStop() {
        var engine = StayLitEngine()
        engine.startManual(duration: .indefinite, at: baseDate)

        let active = engine.evaluate(at: baseDate)
        #expect(active == .active(
            mode: .displayAndSystem,
            triggers: ActiveTriggers(manual: .indefinite, matchingApps: [])
        ))
        #expect(active.desiredAssertionMode == .displayAndSystem)
        #expect(engine.assertionReason(for: ActiveTriggers(manual: .indefinite, matchingApps: [])) == "StayLit: Manual keep-awake")

        engine.stopManual()
        #expect(engine.evaluate(at: baseDate) == .idle)
    }

    @Test("Manual timed activation expires at deadline")
    func manualTimedExpiry() {
        var engine = StayLitEngine()
        engine.startManual(duration: .minutes(30), at: baseDate)
        let deadline = baseDate.addingTimeInterval(30 * 60)

        #expect(engine.evaluate(at: deadline.addingTimeInterval(-1)).isActive)
        #expect(engine.evaluate(at: deadline) == .idle)
        #expect(engine.evaluate(at: deadline.addingTimeInterval(60)) == .idle)

        #expect(engine.manualTrigger.remainingTime(at: baseDate.addingTimeInterval(600)) == 1200)
        #expect(engine.manualTrigger.remainingTime(at: deadline.addingTimeInterval(10)) == 0)

        let expired = engine.expireTimerIfNeeded(at: deadline)
        #expect(expired)
        #expect(engine.manualTrigger == .off)
        let expiredAgain = engine.expireTimerIfNeeded(at: deadline)
        #expect(!expiredAgain)
    }

    @Test("Non-positive timed duration keeps manual trigger off")
    func nonPositiveDurationIsOff() {
        var engine = StayLitEngine()
        engine.startManual(duration: .minutes(0), at: baseDate)
        #expect(engine.manualTrigger == .off)
        #expect(engine.evaluate(at: baseDate) == .idle)

        engine.startManual(duration: .minutes(-15), at: baseDate)
        #expect(engine.manualTrigger == .off)
        #expect(engine.evaluate(at: baseDate) == .idle)
    }

    @Test("Toggle manual switches on/off and respects expired timers")
    func toggleManualBehavior() {
        var engine = StayLitEngine()
        engine.toggleManual(defaultDuration: .minutes(15), at: baseDate)
        #expect(engine.manualTrigger == .timed(expiresAt: baseDate.addingTimeInterval(900)))

        // Toggling while still active turns it off.
        engine.toggleManual(defaultDuration: .indefinite, at: baseDate.addingTimeInterval(60))
        #expect(engine.manualTrigger == .off)

        // Toggling at or after expiration starts a fresh trigger instead of only clearing it.
        engine.startManual(duration: .minutes(15), at: baseDate)
        engine.toggleManual(defaultDuration: .indefinite, at: baseDate.addingTimeInterval(900))
        #expect(engine.manualTrigger == .indefinite)
    }

    @Test("Global sleep mode updates effective assertion mode")
    func globalSleepModeSwitching() {
        var engine = StayLitEngine(sleepMode: .systemOnly)
        engine.startManual(duration: .indefinite, at: baseDate)
        #expect(engine.evaluate(at: baseDate).desiredAssertionMode == .systemOnly)

        engine.setSleepMode(.displayAndSystem)
        #expect(engine.evaluate(at: baseDate).desiredAssertionMode == .displayAndSystem)
    }

    @Test("App rules activate on launch, ignore disabled/unwatched apps, and deactivate on terminate")
    func appRulesLifecycle() {
        let disabled = AppRule(bundleIdentifier: "com.example.disabled", displayName: "Disabled", isEnabled: false)
        var engine = StayLitEngine(appRules: [xcodeRule, disabled])

        engine.appDidLaunch(RunningApp(bundleIdentifier: "com.example.unwatched", processIdentifier: 1))
        engine.appDidLaunch(RunningApp(bundleIdentifier: disabled.bundleIdentifier, processIdentifier: 1))
        #expect(engine.evaluate(at: baseDate) == .idle)

        engine.appDidLaunch(RunningApp(bundleIdentifier: xcodeRule.bundleIdentifier, processIdentifier: 1))
        let state = engine.evaluate(at: baseDate)
        #expect(state == .active(
            mode: .displayAndSystem,
            triggers: ActiveTriggers(manual: .off, matchingApps: [xcodeRule])
        ))
        #expect(engine.assertionReason(for: ActiveTriggers(manual: .off, matchingApps: [xcodeRule])) == "StayLit: Watching Xcode")

        engine.appDidTerminate(RunningApp(bundleIdentifier: xcodeRule.bundleIdentifier, processIdentifier: 1))
        #expect(engine.evaluate(at: baseDate) == .idle)
    }

    @Test("Multiple watched apps sort deterministically and combine with manual trigger via OR")
    func multipleAppsAndManualLogicalOR() {
        var engine = StayLitEngine(appRules: [xcodeRule, dockerRule])
        engine.setRunningApps([
            RunningApp(bundleIdentifier: xcodeRule.bundleIdentifier, processIdentifier: 1),
            RunningApp(bundleIdentifier: dockerRule.bundleIdentifier, processIdentifier: 2)
        ])
        engine.startManual(duration: .indefinite, at: baseDate)

        let expectedApps = [dockerRule, xcodeRule]
        #expect(engine.evaluate(at: baseDate) == .active(
            mode: .displayAndSystem,
            triggers: ActiveTriggers(manual: .indefinite, matchingApps: expectedApps)
        ))
        #expect(engine.assertionReason(for: ActiveTriggers(manual: .indefinite, matchingApps: expectedApps))
            == "StayLit: Manual keep-awake, Watching Docker +1")

        // Turning off manual still keeps StayLit awake for running watched apps.
        engine.stopManual()
        #expect(engine.evaluate(at: baseDate) == .active(
            mode: .displayAndSystem,
            triggers: ActiveTriggers(manual: .off, matchingApps: expectedApps)
        ))

        // Removing the rules dynamically drops back to idle.
        engine.setAppRules([])
        #expect(engine.evaluate(at: baseDate) == .idle)
    }

    @Test("Strongest sleep mode wins across manual and app rule overrides")
    func strongestSleepModeResolution() {
        let systemOnlyApp = AppRule(
            bundleIdentifier: "com.example.sync",
            displayName: "Sync",
            sleepModeOverride: .systemOnly
        )
        let displayApp = AppRule(
            bundleIdentifier: "com.example.present",
            displayName: "Present",
            sleepModeOverride: .displayAndSystem
        )

        var engine = StayLitEngine(sleepMode: .systemOnly, appRules: [systemOnlyApp, displayApp])
        engine.appDidLaunch(RunningApp(bundleIdentifier: systemOnlyApp.bundleIdentifier, processIdentifier: 1))
        #expect(engine.evaluate(at: baseDate).desiredAssertionMode == .systemOnly)

        engine.appDidLaunch(RunningApp(bundleIdentifier: displayApp.bundleIdentifier, processIdentifier: 1))
        #expect(engine.evaluate(at: baseDate).desiredAssertionMode == .displayAndSystem)

        engine.appDidTerminate(RunningApp(bundleIdentifier: displayApp.bundleIdentifier, processIdentifier: 1))
        #expect(engine.evaluate(at: baseDate).desiredAssertionMode == .systemOnly)
    }

    @Test("Battery Guard pauses only when enabled, unplugged, and triggered by policy")
    func batteryGuardRules() {
        var engine = StayLitEngine(
            batteryGuard: BatteryGuardConfig(isEnabled: true, pauseOnBatteryPower: false, minimumBatteryPercentage: 20),
            powerState: PowerState(isOnACPower: true, batteryPercentage: 10)
        )
        engine.startManual(duration: .indefinite, at: baseDate)

        // AC power never trips even below threshold.
        #expect(engine.evaluate(at: baseDate).isActive)

        // Desktop Mac with nil battery percentage never trips low-battery threshold.
        engine.updatePowerState(PowerState(isOnACPower: false, batteryPercentage: nil))
        #expect(engine.evaluate(at: baseDate).isActive)

        // Above threshold stays active.
        engine.updatePowerState(PowerState(isOnACPower: false, batteryPercentage: 21))
        #expect(engine.evaluate(at: baseDate).isActive)

        // Equal to threshold pauses.
        engine.updatePowerState(PowerState(isOnACPower: false, batteryPercentage: 20))
        #expect(engine.evaluate(at: baseDate) == .pausedByBatteryGuard(
            reason: .lowBattery(current: 20, threshold: 20),
            suppressedTriggers: ActiveTriggers(manual: .indefinite, matchingApps: [])
        ))

        // Below threshold stays paused.
        engine.updatePowerState(PowerState(isOnACPower: false, batteryPercentage: 12))
        #expect(engine.evaluate(at: baseDate).isPausedByBatteryGuard)

        // Recovery on AC resumes active.
        engine.updatePowerState(PowerState(isOnACPower: true, batteryPercentage: 12))
        #expect(engine.evaluate(at: baseDate).isActive)

        // Disabling Battery Guard allows staying awake even at low battery.
        engine.updatePowerState(PowerState(isOnACPower: false, batteryPercentage: 5))
        engine.setBatteryGuard(BatteryGuardConfig(isEnabled: false, pauseOnBatteryPower: true, minimumBatteryPercentage: 50))
        #expect(engine.evaluate(at: baseDate).isActive)
    }

    @Test("Battery Guard AC-only mode pauses immediately on battery and stays idle when no triggers active")
    func batteryGuardACOnlyAndIdle() {
        var engine = StayLitEngine(
            batteryGuard: BatteryGuardConfig(isEnabled: true, pauseOnBatteryPower: true, minimumBatteryPercentage: nil),
            powerState: PowerState(isOnACPower: false, batteryPercentage: 95)
        )

        // No triggers active -> remains idle, not paused.
        #expect(engine.evaluate(at: baseDate) == .idle)

        engine.startManual(duration: .minutes(10), at: baseDate)
        #expect(engine.evaluate(at: baseDate) == .pausedByBatteryGuard(
            reason: .onBatteryPower,
            suppressedTriggers: ActiveTriggers(
                manual: .timed(expiresAt: baseDate.addingTimeInterval(600)),
                matchingApps: []
            )
        ))

        // Timer expiring while paused transitions back to idle.
        #expect(engine.evaluate(at: baseDate.addingTimeInterval(600)) == .idle)

        // Stopping manually while paused also transitions back to idle.
        engine.startManual(duration: .indefinite, at: baseDate)
        #expect(engine.evaluate(at: baseDate).isPausedByBatteryGuard)
        engine.stopManual()
        #expect(engine.evaluate(at: baseDate) == .idle)
    }

    @Test("BatteryGuardConfig clamps minimumBatteryPercentage into 0...100")
    func batteryGuardClampsThreshold() {
        #expect(BatteryGuardConfig(minimumBatteryPercentage: -10).minimumBatteryPercentage == 0)
        #expect(BatteryGuardConfig(minimumBatteryPercentage: 150).minimumBatteryPercentage == 100)
        #expect(BatteryGuardConfig(minimumBatteryPercentage: 35).minimumBatteryPercentage == 35)
        #expect(BatteryGuardConfig(minimumBatteryPercentage: nil).minimumBatteryPercentage == nil)
    }

    @Test("Quick presets contain expected durations")
    func quickPresetsMatchSpec() {
        #expect(KeepAwakeDuration.quickPresets == [
            .minutes(15),
            .minutes(30),
            .minutes(60),
            .minutes(120),
            .indefinite
        ])
        #expect(KeepAwakeDuration.minutes(15).timeInterval == 900)
        #expect(KeepAwakeDuration.indefinite.timeInterval == nil)
    }

    @Test("App rule stays active until its last running instance terminates")
    func multipleInstancesOfSameApp() {
        let first = RunningApp(bundleIdentifier: xcodeRule.bundleIdentifier, processIdentifier: 10)
        let second = RunningApp(bundleIdentifier: xcodeRule.bundleIdentifier, processIdentifier: 11)
        var engine = StayLitEngine(appRules: [xcodeRule], runningApps: [first])

        // The startup scan and a launch notification may both report the same instance.
        engine.appDidLaunch(first)
        engine.appDidLaunch(second)

        engine.appDidTerminate(first)
        #expect(engine.evaluate(at: baseDate).isActive)
        engine.appDidTerminate(second)
        #expect(engine.evaluate(at: baseDate) == .idle)
    }

    @Test("BatteryGuardConfig clamps on assignment and decoding, and round-trips")
    func batteryGuardClampsAssignmentAndDecoding() throws {
        var config = BatteryGuardConfig()
        config.minimumBatteryPercentage = -5
        #expect(config.minimumBatteryPercentage == 0)
        config.minimumBatteryPercentage = 150
        #expect(config.minimumBatteryPercentage == 100)
        config.minimumBatteryPercentage = nil
        #expect(config.minimumBatteryPercentage == nil)

        let json = #"{"isEnabled":true,"pauseOnBatteryPower":false,"minimumBatteryPercentage":150}"#
        let decoded = try JSONDecoder().decode(BatteryGuardConfig.self, from: Data(json.utf8))
        #expect(decoded.minimumBatteryPercentage == 100)

        for original in [config, BatteryGuardConfig(isEnabled: false, pauseOnBatteryPower: true, minimumBatteryPercentage: 35)] {
            let data = try JSONEncoder().encode(original)
            #expect(try JSONDecoder().decode(BatteryGuardConfig.self, from: data) == original)
        }
    }
}
