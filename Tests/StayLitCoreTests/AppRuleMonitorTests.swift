import Foundation
import Testing
@testable import StayLitCore

@MainActor
@Suite("AppRuleMonitor")
struct AppRuleMonitorTests {
    private let xcodeRule = AppRule(bundleIdentifier: "com.apple.dt.Xcode", displayName: "Xcode")

    @Test("Start seeds initial running apps once and is idempotent")
    func startSeedsInitialAppsAndIsIdempotent() {
        let firstXcode = RunningApp(bundleIdentifier: xcodeRule.bundleIdentifier, processIdentifier: 100)
        let workspace = FakeWorkspaceObserver(initialApps: [firstXcode])
        let power = FakePowerAssertionController()
        let timer = FakeTimerScheduler()
        let controller = StayLitController(
            engine: StayLitEngine(appRules: [xcodeRule]),
            powerController: power,
            timerScheduler: timer,
            clock: FakeClock()
        )
        let monitor = AppRuleMonitor(workspace: workspace, controller: controller)

        monitor.start()
        monitor.start()

        #expect(monitor.isRunning)
        #expect(workspace.isObserving)
        #expect(workspace.startCount == 1)
        #expect(controller.effectiveState.isActive)
        #expect(power.activeMode == .displayAndSystem)
    }

    @Test("Forwards launch and terminate events and keeps assertion until last instance quits")
    func launchAndTerminateMultiInstance() {
        let firstXcode = RunningApp(bundleIdentifier: xcodeRule.bundleIdentifier, processIdentifier: 100)
        let secondXcode = RunningApp(bundleIdentifier: xcodeRule.bundleIdentifier, processIdentifier: 200)
        let workspace = FakeWorkspaceObserver()
        let power = FakePowerAssertionController()
        let controller = StayLitController(
            engine: StayLitEngine(appRules: [xcodeRule]),
            powerController: power,
            timerScheduler: FakeTimerScheduler(),
            clock: FakeClock()
        )
        let monitor = AppRuleMonitor(workspace: workspace, controller: controller)

        monitor.start()
        #expect(power.activeMode == nil)

        workspace.simulateLaunch(firstXcode)
        #expect(power.activeMode == .displayAndSystem)

        workspace.simulateLaunch(secondXcode)
        workspace.simulateTerminate(firstXcode)
        #expect(power.activeMode == .displayAndSystem)

        workspace.simulateTerminate(secondXcode)
        #expect(power.activeMode == nil)
    }

    @Test("Stop unsubscribes from workspace events and is idempotent")
    func stopUnsubscribes() {
        let workspace = FakeWorkspaceObserver()
        let power = FakePowerAssertionController()
        let controller = StayLitController(
            engine: StayLitEngine(appRules: [xcodeRule]),
            powerController: power,
            timerScheduler: FakeTimerScheduler(),
            clock: FakeClock()
        )
        let monitor = AppRuleMonitor(workspace: workspace, controller: controller)

        monitor.start()
        monitor.stop()
        monitor.stop()

        #expect(!monitor.isRunning)
        #expect(!workspace.isObserving)
        #expect(workspace.stopCount == 1)

        workspace.simulateLaunch(RunningApp(bundleIdentifier: xcodeRule.bundleIdentifier, processIdentifier: 42))
        #expect(power.activeMode == nil)
    }
}
