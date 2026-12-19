import AppKit
import Foundation

/// Observes system wake events via `NSWorkspace.didWakeNotification`.
@MainActor
public final class SystemWakeObserver: SystemWakeObserving {
    private let notificationCenter: NotificationCenter
    private var registration: NotificationRegistration?

    /// Creates a system wake observer backed by `NSWorkspace.shared.notificationCenter`.
    public init(notificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter) {
        self.notificationCenter = notificationCenter
    }

    /// Registers for wake notifications, replacing any prior registration.
    public func startObserving(onWake: @escaping @MainActor () -> Void) {
        stopObserving()
        let token = notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                onWake()
            }
        }
        registration = NotificationRegistration(center: notificationCenter, token: token)
    }

    /// Removes the wake notification observer. Safe to call repeatedly.
    public func stopObserving() {
        registration = nil
    }
}
