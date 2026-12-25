import Foundation

/// Observes system clock changes via `NSSystemClockDidChange`.
@MainActor
public final class SystemClockChangeObserver: SystemClockChangeObserving {
    private let notificationCenter: NotificationCenter
    private var registration: NotificationRegistration?

    /// Creates a clock change observer backed by `NotificationCenter.default`.
    public init(notificationCenter: NotificationCenter = .default) {
        self.notificationCenter = notificationCenter
    }

    /// Registers for clock change notifications, replacing any prior registration.
    public func startObserving(onClockChange: @escaping @MainActor () -> Void) {
        stopObserving()
        let token = notificationCenter.addObserver(
            forName: .NSSystemClockDidChange,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                onClockChange()
            }
        }
        registration = NotificationRegistration(center: notificationCenter, token: token)
    }

    /// Removes the clock change observer. Safe to call repeatedly.
    public func stopObserving() {
        registration = nil
    }
}
