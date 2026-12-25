import Foundation

/// One-shot timer scheduler anchored to wall-clock deadlines, system wake, and clock changes.
///
/// Only observes wake and clock change notifications while a deadline is pending, so idle overhead is zero.
/// If a deadline passes while the Mac sleeps or because the clock jumps forward, the pending callback
/// fires as soon as the notification arrives.
@MainActor
public final class WallClockTimerScheduler: TimerScheduling {
    /// Schedules a single delayed callback and returns a closure that cancels it.
    public typealias DelayScheduler = @MainActor (
        _ delay: TimeInterval,
        _ handler: @escaping @MainActor () -> Void
    ) -> @MainActor () -> Void

    private let clock: any StayLitClock
    private let wakeObserver: any SystemWakeObserving
    private let clockChangeObserver: any SystemClockChangeObserving
    private let scheduleDelay: DelayScheduler
    private var pendingDeadline: Date?
    private var pendingHandler: (@MainActor () -> Void)?
    private var cancelDelay: (@MainActor () -> Void)?

    /// Creates a wall-clock timer scheduler.
    public init(
        clock: any StayLitClock = SystemClock(),
        wakeObserver: any SystemWakeObserving = SystemWakeObserver(),
        clockChangeObserver: any SystemClockChangeObserving = SystemClockChangeObserver(),
        scheduleDelay: DelayScheduler? = nil
    ) {
        self.clock = clock
        self.wakeObserver = wakeObserver
        self.clockChangeObserver = clockChangeObserver
        self.scheduleDelay = scheduleDelay ?? Self.defaultDelayScheduler
    }

    /// Schedules a one-shot callback for `deadline`, replacing any existing timer.
    public func schedule(at deadline: Date, handler: @escaping @MainActor () -> Void) {
        cancel()
        pendingDeadline = deadline
        pendingHandler = handler
        wakeObserver.startObserving { [weak self] in
            self?.recheckDeadline()
        }
        clockChangeObserver.startObserving { [weak self] in
            self?.recheckDeadline()
        }
        armTimer(for: deadline)
    }

    /// Cancels the pending timer and stops wake and clock change observation. Safe to call repeatedly.
    public func cancel() {
        cancelDelay?()
        cancelDelay = nil
        pendingDeadline = nil
        pendingHandler = nil
        wakeObserver.stopObserving()
        clockChangeObserver.stopObserving()
    }

    private func armTimer(for deadline: Date) {
        let delay = max(0, deadline.timeIntervalSince(clock.now))
        cancelDelay = scheduleDelay(delay) { [weak self] in
            self?.firePending()
        }
    }

    /// Fires or re-arms the pending timer, whose delay no longer matches the wall clock.
    private func recheckDeadline() {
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
