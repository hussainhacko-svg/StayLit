import Testing
@testable import StayLitCore

@Suite("MenuBarVisualState")
struct MenuBarVisualStateTests {
    private let manualTriggers = ActiveTriggers(manual: .indefinite, matchingApps: [])

    @Test("Idle effective state resolves to idle")
    func idleResolvesToIdle() {
        let resolved = MenuBarVisualState.resolve(
            effectiveState: .idle,
            heldAssertionMode: nil,
            lastAssertionError: nil
        )
        #expect(resolved == .idle)
    }

    @Test("Active effective state with held assertion resolves to active with held mode")
    func activeWithHeldAssertionResolvesToActive() {
        let resolved = MenuBarVisualState.resolve(
            effectiveState: .active(mode: .displayAndSystem, triggers: manualTriggers),
            heldAssertionMode: .systemOnly,
            lastAssertionError: nil
        )
        #expect(resolved == .active(.systemOnly))
    }

    @Test("Active effective state with no held assertion resolves to idle")
    func activeWithoutHeldAssertionNeverShowsAwake() {
        let resolved = MenuBarVisualState.resolve(
            effectiveState: .active(mode: .displayAndSystem, triggers: manualTriggers),
            heldAssertionMode: nil,
            lastAssertionError: nil
        )
        #expect(resolved == .idle)
    }

    @Test("Assertion error takes precedence over active effective state")
    func errorTakesPrecedence() {
        let resolved = MenuBarVisualState.resolve(
            effectiveState: .active(mode: .displayAndSystem, triggers: manualTriggers),
            heldAssertionMode: nil,
            lastAssertionError: "IOPMAssertionCreateWithName failed"
        )
        #expect(resolved == .error(message: "IOPMAssertionCreateWithName failed"))
    }

    @Test("Battery Guard pause resolves to pausedByBatteryGuard")
    func batteryGuardPauseResolves() {
        let reason = BatteryGuardPauseReason.lowBattery(current: 15, threshold: 20)
        let resolved = MenuBarVisualState.resolve(
            effectiveState: .pausedByBatteryGuard(reason: reason, suppressedTriggers: manualTriggers),
            heldAssertionMode: nil,
            lastAssertionError: nil
        )
        #expect(resolved == .pausedByBatteryGuard(reason))
    }
}
