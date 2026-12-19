import Foundation
import StayLitCore

/// Mutable test clock for deterministic unit tests (single-threaded test usage only).
final class FakeClock: StayLitClock, @unchecked Sendable {
    var now: Date

    init(now: Date = Date(timeIntervalSince1970: 1_700_000_000)) {
        self.now = now
    }

    func advance(by interval: TimeInterval) {
        now = now.addingTimeInterval(interval)
    }
}
