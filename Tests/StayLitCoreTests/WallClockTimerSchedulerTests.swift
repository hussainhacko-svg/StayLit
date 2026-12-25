import Foundation
import Testing
@testable import StayLitCore

@MainActor
@Suite("WallClockTimerScheduler")
struct WallClockTimerSchedulerTests {
    @MainActor
    private final class Harness {
        let clock = FakeClock()
        let wakeObserver = FakeSystemWakeObserver()
        let clockChangeObserver = FakeSystemClockChangeObserver()
        private(set) var scheduledDelays: [TimeInterval] = []
        private(set) var cancelCalls = 0
        private var pendingHandlers: [Int: @MainActor () -> Void] = [:]
        private var nextToken = 1
        private var _scheduler: WallClockTimerScheduler?
        var scheduler: WallClockTimerScheduler {
            if let _scheduler {
                return _scheduler
            }
            let created = WallClockTimerScheduler(
                clock: clock,
                wakeObserver: wakeObserver,
                clockChangeObserver: clockChangeObserver
            ) { [unowned self] delay, handler in
                let token = nextToken
                nextToken += 1
                scheduledDelays.append(delay)
                pendingHandlers[token] = handler
                return { [unowned self] in
                    cancelCalls += 1
                    pendingHandlers[token] = nil
                }
            }
            _scheduler = created
            return created
        }

        var pendingCount: Int { pendingHandlers.count }

        func fireLatest() {
            guard let maxToken = pendingHandlers.keys.max(),
                  let handler = pendingHandlers.removeValue(forKey: maxToken) else {
                return
            }
            handler()
        }
    }

    @Test("Schedules one-shot timer, fires once, and stops wake observation")
    func scheduleFireAndStopWakeObservation() {
        let harness = Harness()
        var fireCount = 0
        let deadline = harness.clock.now.addingTimeInterval(900)

        harness.scheduler.schedule(at: deadline) { fireCount += 1 }
        #expect(harness.scheduledDelays == [900])
        #expect(harness.wakeObserver.isObserving)
        #expect(harness.pendingCount == 1)

        harness.fireLatest()
        #expect(fireCount == 1)
        #expect(!harness.wakeObserver.isObserving)
        #expect(harness.pendingCount == 0)
    }

    @Test("Rescheduling cancels previous timer and updates deadline")
    func reschedulingReplacesPriorTimer() {
        let harness = Harness()
        var firstFired = false
        var secondFired = false

        harness.scheduler.schedule(at: harness.clock.now.addingTimeInterval(600)) { firstFired = true }
        harness.scheduler.schedule(at: harness.clock.now.addingTimeInterval(1800)) { secondFired = true }

        #expect(harness.cancelCalls == 1)
        #expect(harness.scheduledDelays == [600, 1800])
        #expect(harness.pendingCount == 1)

        harness.fireLatest()
        #expect(!firstFired)
        #expect(secondFired)
    }

    @Test("Cancel clears pending timer and stops wake observation")
    func cancelClearsTimerAndWakeObserver() {
        let harness = Harness()
        var fired = false

        harness.scheduler.schedule(at: harness.clock.now.addingTimeInterval(300)) { fired = true }
        harness.scheduler.cancel()

        #expect(!fired)
        #expect(harness.pendingCount == 0)
        #expect(!harness.wakeObserver.isObserving)
        #expect(harness.cancelCalls == 1)
    }

    @Test("System wake after deadline fires immediately and stops wake observation")
    func wakeAfterDeadlineFiresImmediately() {
        let harness = Harness()
        var fireCount = 0

        harness.scheduler.schedule(at: harness.clock.now.addingTimeInterval(300)) { fireCount += 1 }
        harness.clock.advance(by: 600)
        harness.wakeObserver.simulateWake()

        #expect(fireCount == 1)
        #expect(!harness.wakeObserver.isObserving)
        #expect(harness.pendingCount == 0)
    }

    @Test("System wake before deadline re-arms timer with remaining wall-clock delay")
    func wakeBeforeDeadlineRearmsTimer() {
        let harness = Harness()
        var fireCount = 0

        harness.scheduler.schedule(at: harness.clock.now.addingTimeInterval(900)) { fireCount += 1 }
        harness.clock.advance(by: 250)
        harness.wakeObserver.simulateWake()

        #expect(fireCount == 0)
        #expect(harness.wakeObserver.isObserving)
        #expect(harness.scheduledDelays == [900, 650])
        #expect(harness.pendingCount == 1)
    }

    @Test("Past deadline schedules delay 0 asynchronously instead of firing synchronously")
    func pastDeadlineIsAsynchronous() {
        let harness = Harness()
        var fired = false

        harness.scheduler.schedule(at: harness.clock.now.addingTimeInterval(-10)) { fired = true }
        #expect(!fired)
        #expect(harness.scheduledDelays == [0])

        harness.fireLatest()
        #expect(fired)
    }

    @Test("Clock jumping past the deadline fires immediately and stops observation")
    func clockJumpPastDeadlineFiresImmediately() {
        let harness = Harness()
        var fireCount = 0

        harness.scheduler.schedule(at: harness.clock.now.addingTimeInterval(300)) { fireCount += 1 }
        #expect(harness.clockChangeObserver.isObserving)
        harness.clock.advance(by: 600)
        harness.clockChangeObserver.simulateClockChange()

        #expect(fireCount == 1)
        #expect(!harness.clockChangeObserver.isObserving)
        #expect(!harness.wakeObserver.isObserving)
        #expect(harness.pendingCount == 0)
    }

    @Test("Clock change before the deadline re-arms with the new delay", arguments: [250.0, -250.0])
    func clockChangeBeforeDeadlineRearmsTimer(jump: TimeInterval) {
        let harness = Harness()
        var fireCount = 0

        harness.scheduler.schedule(at: harness.clock.now.addingTimeInterval(900)) { fireCount += 1 }
        harness.clock.advance(by: jump)
        harness.clockChangeObserver.simulateClockChange()

        #expect(fireCount == 0)
        #expect(harness.scheduledDelays == [900, 900 - jump])
        #expect(harness.pendingCount == 1)
        #expect(harness.clockChangeObserver.isObserving)
    }

    @Test("Clock changes are observed only while a deadline is pending")
    func observesClockOnlyWhilePending() {
        let harness = Harness()
        _ = harness.scheduler
        #expect(!harness.clockChangeObserver.isObserving)

        harness.scheduler.schedule(at: harness.clock.now.addingTimeInterval(300)) {}
        #expect(harness.clockChangeObserver.isObserving)

        harness.scheduler.cancel()
        #expect(!harness.clockChangeObserver.isObserving)
    }
}
