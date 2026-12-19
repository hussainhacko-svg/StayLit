import AppKit
import Foundation

/// Observes running applications via KVO on `NSWorkspace.runningApplications` (non-UI APIs only).
///
/// KVO is used instead of `didLaunchApplicationNotification` / `didTerminateApplicationNotification`
/// because macOS does not post those for menu-bar-only (`LSUIElement`) or background apps.
@MainActor
public final class SystemWorkspaceObserver: WorkspaceObserving {
    private let workspace: NSWorkspace
    /// Invalidates itself when released, so discarding this observer stops observation.
    private var observation: NSKeyValueObservation?
    private var knownApps: Set<RunningApp> = []
    private var onLaunch: (@MainActor (RunningApp) -> Void)?
    private var onTerminate: (@MainActor (RunningApp) -> Void)?

    /// Creates a workspace observer backed by `NSWorkspace.shared`.
    public init(workspace: NSWorkspace = .shared) {
        self.workspace = workspace
    }

    /// Returns all currently running applications that have a non-empty bundle identifier.
    public func runningApps() -> Set<RunningApp> {
        var result = Set<RunningApp>()
        for app in workspace.runningApplications {
            if let bundleIdentifier = app.bundleIdentifier, !bundleIdentifier.isEmpty {
                result.insert(RunningApp(bundleIdentifier: bundleIdentifier, processIdentifier: app.processIdentifier))
            }
        }
        return result
    }

    /// Begins observing launches and terminations, replacing any prior registration.
    ///
    /// Apps already running are not reported; read them with `runningApps()`.
    public func startObserving(
        onLaunch: @escaping @MainActor (RunningApp) -> Void,
        onTerminate: @escaping @MainActor (RunningApp) -> Void
    ) {
        stopObserving()
        self.onLaunch = onLaunch
        self.onTerminate = onTerminate
        // AppKit only updates `runningApplications` from the main run loop, so KVO arrives on the main thread.
        observation = workspace.observe(\.runningApplications) { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.handleRunningAppsChanged()
            }
        }
        knownApps = runningApps()
    }

    /// Stops observing. Safe to call repeatedly.
    public func stopObserving() {
        observation?.invalidate()
        observation = nil
        knownApps = []
        onLaunch = nil
        onTerminate = nil
    }

    private func handleRunningAppsChanged() {
        let current = runningApps()
        let previous = knownApps
        knownApps = current
        for app in current.subtracting(previous) {
            onLaunch?(app)
        }
        for app in previous.subtracting(current) {
            onTerminate?(app)
        }
    }
}
