import Foundation
import StayLitCore

/// Fake one-shot timer scheduler for deterministic unit tests.
@MainActor
final class FakeTimerScheduler: TimerScheduling {
    private(set) var scheduledDeadlines: [Date] = []
    private(set) var cancelCount = 0
    private(set) var pendingDeadline: Date?
    private var handler: (@MainActor () -> Void)?

    func schedule(at deadline: Date, handler: @escaping @MainActor () -> Void) {
        scheduledDeadlines.append(deadline)
        pendingDeadline = deadline
        self.handler = handler
    }

    func cancel() {
        cancelCount += 1
        pendingDeadline = nil
        handler = nil
    }

    /// Simulates the pending one-shot timer firing.
    func fire() {
        let callback = handler
        pendingDeadline = nil
        handler = nil
        callback?()
    }
}
