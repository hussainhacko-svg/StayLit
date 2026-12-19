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

    @Test("All visual states expose distinct SF Symbol names")
    func visualStatesExposeDistinctSymbols() {
        let states: [MenuBarVisualState] = [
            .idle,
            .active(.displayAndSystem),
            .active(.systemOnly),
            .pausedByBatteryGuard(.onBatteryPower),
            .error(message: "Failure")
        ]
        #expect(states.map(\.symbolName) == [
            "sun.max",
            "sun.max.fill",
            "sun.horizon.fill",
            "pause.circle",
            "exclamationmark.triangle.fill"
        ])
        #expect(Set(states.map(\.symbolName)).count == states.count)
    }

    @Test("Visual state tooltips describe state and Battery Guard pause reasons")
    func visualStateToolTips() {
        #expect(MenuBarVisualState.idle.toolTip == "StayLit: Idle")
        #expect(MenuBarVisualState.active(.displayAndSystem).toolTip == "StayLit: Keeping Display & System Awake")
        #expect(MenuBarVisualState.active(.systemOnly).toolTip == "StayLit: Keeping System Awake (Display May Sleep)")
        #expect(
            MenuBarVisualState.pausedByBatteryGuard(.onBatteryPower).toolTip
                == "StayLit: Paused by Battery Guard (AC only)"
        )
        #expect(
            MenuBarVisualState.pausedByBatteryGuard(.lowBattery(current: 15, threshold: 20)).toolTip
                == "StayLit: Paused by Battery Guard (15% ≤ 20%)"
        )
        #expect(
            MenuBarVisualState.error(message: "IOPMAssertionCreateWithName failed").toolTip
                == "StayLit: Assertion Error — IOPMAssertionCreateWithName failed"
        )
    }
}
