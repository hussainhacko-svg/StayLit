import Foundation
import Testing
@testable import StayLitCore

@Suite("CountdownFormatter")
struct CountdownFormatterTests {
    @Test("Formats remaining seconds across zero, sub-second, minutes, and hours")
    func formatsRemainingSeconds() {
        #expect(CountdownFormatter.formatRemaining(-5) == "0:00")
        #expect(CountdownFormatter.formatRemaining(0) == "0:00")
        #expect(CountdownFormatter.formatRemaining(0.2) == "0:01")
        #expect(CountdownFormatter.formatRemaining(45) == "0:45")
        #expect(CountdownFormatter.formatRemaining(59) == "0:59")
        #expect(CountdownFormatter.formatRemaining(60) == "1:00")
        #expect(CountdownFormatter.formatRemaining(899) == "14:59")
        #expect(CountdownFormatter.formatRemaining(3599) == "59:59")
        #expect(CountdownFormatter.formatRemaining(3600) == "1h 00m")
        #expect(CountdownFormatter.formatRemaining(3660) == "1h 01m")
        #expect(CountdownFormatter.formatRemaining(7200) == "2h 00m")
    }

    @Test("Formats quick preset labels")
    func formatsPresetLabels() {
        let labels = KeepAwakeDuration.quickPresets.map(CountdownFormatter.presetLabel(for:))
        #expect(labels == ["15m", "30m", "1h", "2h", "∞"])
        #expect(CountdownFormatter.presetLabel(for: .minutes(90)) == "90m")
        #expect(CountdownFormatter.presetLabel(for: .minutes(180)) == "3h")
    }
}
