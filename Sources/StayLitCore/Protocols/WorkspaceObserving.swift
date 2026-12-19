import Foundation

/// Abstraction over observing running applications and their launch/termination events.
@MainActor
public protocol WorkspaceObserving: AnyObject {
    /// Returns the snapshot of currently running applications with bundle identifiers.
    func runningApps() -> Set<RunningApp>

    /// Begins delivering launch and termination events.
    func startObserving(
        onLaunch: @escaping @MainActor (RunningApp) -> Void,
        onTerminate: @escaping @MainActor (RunningApp) -> Void
    )

    /// Stops delivering launch and termination events.
    func stopObserving()
}
