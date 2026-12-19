import Foundation

/// Seeds running apps once and forwards launch/termination events to `StayLitController`.
@MainActor
public final class AppRuleMonitor {
    private let workspace: any WorkspaceObserving
    private let controller: StayLitController

    /// Whether the monitor is currently observing workspace events.
    public private(set) var isRunning = false

    /// Creates an app rule monitor connected to `controller`.
    public init(
        workspace: any WorkspaceObserving = SystemWorkspaceObserver(),
        controller: StayLitController
    ) {
        self.workspace = workspace
        self.controller = controller
    }

    /// Begins observing launch/terminate events and seeds currently running apps once.
    public func start() {
        guard !isRunning else {
            return
        }
        isRunning = true
        workspace.startObserving(
            onLaunch: { [weak self] app in
                self?.controller.appDidLaunch(app)
            },
            onTerminate: { [weak self] app in
                self?.controller.appDidTerminate(app)
            }
        )
        controller.setRunningApps(workspace.runningApps())
    }

    /// Stops observing workspace events. Safe to call repeatedly.
    public func stop() {
        guard isRunning else {
            return
        }
        isRunning = false
        workspace.stopObserving()
    }
}
