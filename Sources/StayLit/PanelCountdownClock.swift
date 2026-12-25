import Foundation
import Observation
import StayLitCore

@MainActor
@Observable
final class PanelCountdownClock {
    private(set) var now: Date
    @ObservationIgnored
    private var timer: Timer?
    @ObservationIgnored
    private let clock: any StayLitClock

    init(clock: any StayLitClock = SystemClock()) {
        self.clock = clock
        self.now = clock.now
    }

    /// Refreshes `now` and starts ticking if needed.
    ///
    /// `now` is refreshed even while already ticking: a stale value would overstate a newly started timer.
    func start() {
        now = clock.now
        guard timer == nil else {
            return
        }
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else {
                    return
                }
                self.now = self.clock.now
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}
