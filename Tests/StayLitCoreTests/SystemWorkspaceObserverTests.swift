import AppKit
import Testing
@testable import StayLitCore

/// Stand-in for a running app; no real process is involved.
private final class StubRunningApplication: NSRunningApplication, @unchecked Sendable {
    private let stubBundleIdentifier: String?
    private let stubProcessIdentifier: pid_t

    init(bundleIdentifier: String?, processIdentifier: pid_t) {
        stubBundleIdentifier = bundleIdentifier
        stubProcessIdentifier = processIdentifier
        super.init()
    }

    override var bundleIdentifier: String? { stubBundleIdentifier }
    override var processIdentifier: pid_t { stubProcessIdentifier }
}

/// Workspace whose running apps change through KVO only, without posting launch/quit notifications,
/// exactly as macOS behaves for menu-bar-only and background apps.
private final class StubWorkspace: NSWorkspace, @unchecked Sendable {
    private var apps: [NSRunningApplication] = []

    override var runningApplications: [NSRunningApplication] { apps }

    func setApps(_ newApps: [NSRunningApplication]) {
        willChangeValue(for: \.runningApplications)
        apps = newApps
        didChangeValue(for: \.runningApplications)
    }
}

@MainActor
@Suite("SystemWorkspaceObserver")
struct SystemWorkspaceObserverTests {
    private let agentID = "com.example.agent"

    @Test("Detects launch and quit of apps that post no workspace notifications")
    func detectsAppsWithoutNotifications() {
        let workspace = StubWorkspace()
        let observer = SystemWorkspaceObserver(workspace: workspace)
        let existing = StubRunningApplication(bundleIdentifier: "com.example.existing", processIdentifier: 1)
        let first = StubRunningApplication(bundleIdentifier: agentID, processIdentifier: 10)
        let second = StubRunningApplication(bundleIdentifier: agentID, processIdentifier: 11)
        let unbundled = StubRunningApplication(bundleIdentifier: nil, processIdentifier: 12)
        workspace.setApps([existing])

        var launched: [RunningApp] = []
        var terminated: [RunningApp] = []
        observer.startObserving(onLaunch: { launched.append($0) }, onTerminate: { terminated.append($0) })
        #expect(launched.isEmpty)

        workspace.setApps([existing, first])
        workspace.setApps([existing, first, second, unbundled])
        #expect(launched.map(\.processIdentifier) == [10, 11])

        workspace.setApps([existing, second])
        #expect(terminated == [RunningApp(bundleIdentifier: agentID, processIdentifier: 10)])

        observer.stopObserving()
        workspace.setApps([])
        #expect(terminated.count == 1)
    }

    @Test("Quitting a watched menu-bar-only app that was running at startup releases the assertion")
    func quittingSeededAgentReleasesAssertion() {
        let workspace = StubWorkspace()
        workspace.setApps([StubRunningApplication(bundleIdentifier: agentID, processIdentifier: 10)])
        let power = FakePowerAssertionController()
        let controller = StayLitController(
            engine: StayLitEngine(appRules: [AppRule(bundleIdentifier: agentID, displayName: "Agent")]),
            powerController: power,
            timerScheduler: FakeTimerScheduler(),
            clock: FakeClock()
        )
        let monitor = AppRuleMonitor(workspace: SystemWorkspaceObserver(workspace: workspace), controller: controller)

        monitor.start()
        #expect(power.activeMode == .displayAndSystem)

        workspace.setApps([])
        #expect(power.activeMode == nil)
    }

    @Test("Discarding the observer without stopping ends observation")
    func discardingStopsObservation() {
        let workspace = StubWorkspace()
        var launches = 0
        weak var released: SystemWorkspaceObserver?
        do {
            let observer = SystemWorkspaceObserver(workspace: workspace)
            released = observer
            observer.startObserving(onLaunch: { _ in launches += 1 }, onTerminate: { _ in })
        }
        #expect(released == nil)
        workspace.setApps([StubRunningApplication(bundleIdentifier: agentID, processIdentifier: 10)])
        #expect(launches == 0)
    }
}
