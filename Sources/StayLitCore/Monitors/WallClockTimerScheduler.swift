import Foundation

/// One-shot timer scheduler anchored to wall-clock deadlines and system wake events.
///
/// Only observes `NSWorkspace.didWakeNotification` while a deadline is pending, so idle overhead is zero.
/// If a deadline passes while the Mac sleeps, waking immediately triggers the pending callback.
@MainActor
public final class WallClockTimerScheduler: TimerScheduling {
    /// Schedules a single delayed callback and returns a closure that cancels it.
    public typealias DelayScheduler = @MainActor (
        _ delay: TimeInterval,
        _ handler: @escaping @MainActor () -> Void
    ) -> @MainActor () -> Void

    private let clock: any StayLitClock
    private let wakeObserver: any SystemWakeObserving
    private let scheduleDelay: DelayScheduler
    private var pendingDeadline: Date?
    private var pendingHandler: (@MainActor () -> Void)?
    private var cancelDelay: (@MainActor () -> Void)?

    /// Creates a wall-clock timer scheduler.
    public init(
        clock: any StayLitClock = SystemClock(),
        wakeObserver: any SystemWakeObserving = SystemWakeObserver(),
        scheduleDelay: DelayScheduler? = nil
    ) {
        self.clock = clock
        self.wakeObserver = wakeObserver
        self.scheduleDelay = scheduleDelay ?? Self.defaultDelayScheduler
    }

    /// Schedules a one-shot callback for `deadline`, replacing any existing timer.
    public func schedule(at deadline: Date, handler: @escaping @MainActor () -> Void) {
        cancel()
        pendingDeadline = deadline
        pendingHandler = handler
        wakeObserver.startObserving { [weak self] in
            self?.handleSystemWake()
        }
        armTimer(for: deadline)
    }

    /// Cancels the pending timer and stops wake observation. Safe to call repeatedly.
    public func cancel() {
        cancelDelay?()
        cancelDelay = nil
        pendingDeadline = nil
        pendingHandler = nil
        wakeObserver.stopObserving()
    }

    private func armTimer(for deadline: Date) {
        let delay = max(0, deadline.timeIntervalSince(clock.now))
        cancelDelay = scheduleDelay(delay) { [weak self] in
            self?.firePending()
        }
    }

    private func handleSystemWake() {
        guard let deadline = pendingDeadline else {
            return
        }
        if clock.now >= deadline {
            firePending()
        } else {
            cancelDelay?()
            cancelDelay = nil
            armTimer(for: deadline)
        }
    }

    private func firePending() {
        let handler = pendingHandler
        cancel()
        handler?()
    }

    private static let defaultDelayScheduler: DelayScheduler = { delay, handler in
        let timer = Timer(timeInterval: max(0, delay), repeats: false) { _ in
            MainActor.assumeIsolated {
                handler()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        return {
            timer.invalidate()
        }
    }
}
