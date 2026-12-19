import Foundation
import Observation

@MainActor
@Observable
final class PanelCountdownClock {
    private(set) var now: Date
    @ObservationIgnored
    private var timer: Timer?

    init(initialDate: Date = Date()) {
        self.now = initialDate
    }

    func start() {
        guard timer == nil else {
            return
        }
        now = Date()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.now = Date()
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
