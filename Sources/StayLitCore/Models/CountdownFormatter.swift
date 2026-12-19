import Foundation

/// Pure formatting helpers for countdown timers and quick-duration preset labels.
public enum CountdownFormatter {
    /// Formats a remaining duration in seconds for display in the popover panel.
    ///
    /// Values `<= 0` render as `"0:00"`. Fractional positive seconds round up to the next
    /// whole second so a nearly finished timer never displays `"0:00"` before expiring.
    /// Durations of one hour or more render as `Xh YYm`; shorter durations render as `M:SS`.
    public static func formatRemaining(_ seconds: TimeInterval) -> String {
        let clamped = max(0, seconds)
        let totalSeconds = Int(ceil(clamped))

        if totalSeconds >= 3600 {
            let hours = totalSeconds / 3600
            let minutes = (totalSeconds % 3600) / 60
            return String(format: "%dh %02dm", hours, minutes)
        }

        let minutes = totalSeconds / 60
        let remainingSeconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, remainingSeconds)
    }

    /// Returns a compact button label for a quick-timer duration preset.
    public static func presetLabel(for duration: KeepAwakeDuration) -> String {
        switch duration {
        case .indefinite:
            return "∞"
        case .minutes(let minutes):
            if minutes > 0 && minutes % 60 == 0 {
                return "\(minutes / 60)h"
            }
            return "\(minutes)m"
        }
    }
}
