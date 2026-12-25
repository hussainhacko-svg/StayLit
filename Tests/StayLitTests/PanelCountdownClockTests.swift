import Foundation
import StayLitCore
import Testing
@testable import StayLit

@MainActor
@Suite("PanelCountdownClock")
struct PanelCountdownClockTests {
    private final class ManualClock: StayLitClock, @unchecked Sendable {
        var now = Date(timeIntervalSinceReferenceDate: 0)
    }

    @Test("Switching timers between ticks never shows more than the chosen duration")
    func startWhileTickingRefreshesNow() {
        let clock = ManualClock()
        let countdown = PanelCountdownClock(clock: clock)
        countdown.start()
        defer { countdown.stop() }

        clock.now += 0.7
        let deadline = clock.now.addingTimeInterval(15 * 60)
        countdown.start()

        let remaining = deadline.timeIntervalSince(countdown.now)
        #expect(CountdownFormatter.formatRemaining(remaining) == "15:00")
    }
}
