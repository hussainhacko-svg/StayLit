import Foundation
import StayLitCore

/// Fake workspace observer for deterministic monitor tests.
@MainActor
final class FakeWorkspaceObserver: WorkspaceObserving {
    var initialApps: Set<RunningApp>
    private(set) var isObserving = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private var onLaunch: (@MainActor (RunningApp) -> Void)?
    private var onTerminate: (@MainActor (RunningApp) -> Void)?

    init(initialApps: Set<RunningApp> = []) {
        self.initialApps = initialApps
    }

    func runningApps() -> Set<RunningApp> {
        initialApps
    }

    func startObserving(
        onLaunch: @escaping @MainActor (RunningApp) -> Void,
        onTerminate: @escaping @MainActor (RunningApp) -> Void
    ) {
        isObserving = true
        startCount += 1
        self.onLaunch = onLaunch
        self.onTerminate = onTerminate
    }

    func stopObserving() {
        isObserving = false
        stopCount += 1
        onLaunch = nil
        onTerminate = nil
    }

    func simulateLaunch(_ app: RunningApp) {
        onLaunch?(app)
    }

    func simulateTerminate(_ app: RunningApp) {
        onTerminate?(app)
    }
}
