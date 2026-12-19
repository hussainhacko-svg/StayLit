import Foundation

/// Explains when app rules make the effective sleep mode differ from the user's default.
public enum AppRuleOverrideNote {
    /// Returns a short note for the panel, or `nil` when no app rule override changes the sleep mode.
    public static func text(for state: EffectiveState, defaultMode: SleepMode) -> String? {
        guard case .active(let effectiveMode, let triggers) = state,
              effectiveMode != defaultMode,
              let app = triggers.matchingApps.first(where: { $0.sleepModeOverride == effectiveMode }) else {
            return nil
        }
        switch effectiveMode {
        case .displayAndSystem:
            return "Display kept awake by \(app.displayName)"
        case .systemOnly:
            return "Display may sleep (rule for \(app.displayName))"
        }
    }
}
