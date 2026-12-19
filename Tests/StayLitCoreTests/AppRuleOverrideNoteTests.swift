import Testing
@testable import StayLitCore

@Suite("AppRuleOverrideNote")
struct AppRuleOverrideNoteTests {
    private func state(mode: SleepMode, override: SleepMode?) -> EffectiveState {
        let rule = AppRule(bundleIdentifier: "com.example.app", displayName: "Example", sleepModeOverride: override)
        return .active(mode: mode, triggers: ActiveTriggers(manual: .off, matchingApps: [rule]))
    }

    @Test("Note matches the direction of the override")
    func noteMatchesDirection() {
        #expect(AppRuleOverrideNote.text(
            for: state(mode: .displayAndSystem, override: .displayAndSystem), defaultMode: .systemOnly
        ) == "Display kept awake by Example")
        #expect(AppRuleOverrideNote.text(
            for: state(mode: .systemOnly, override: .systemOnly), defaultMode: .displayAndSystem
        ) == "Display may sleep (rule for Example)")
    }

    @Test("No note when idle or when the effective mode is the default")
    func noNoteWithoutOverride() {
        #expect(AppRuleOverrideNote.text(for: .idle, defaultMode: .systemOnly) == nil)
        #expect(AppRuleOverrideNote.text(
            for: state(mode: .systemOnly, override: nil), defaultMode: .systemOnly
        ) == nil)
    }
}
