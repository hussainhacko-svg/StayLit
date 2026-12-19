import Foundation

/// Resolved state presented by the menu-bar icon and panel header.
///
/// Accounts for both the desired `EffectiveState` and whether an OS power assertion is
/// actually held, so the UI never claims StayLit is awake when activation failed or no
/// assertion is held.
public enum MenuBarVisualState: Sendable, Equatable, Hashable {
    /// No assertion is held and no error or pause is active.
    case idle

    /// An assertion is actively held for the specified sleep mode.
    case active(SleepMode)

    /// Triggers exist, but Battery Guard paused assertion holding.
    case pausedByBatteryGuard(BatteryGuardPauseReason)

    /// Acquiring a power assertion failed; no assertion is currently held.
    case error(message: String)

    /// SF Symbol name representing this visual state in the menu bar and panel header.
    public var symbolName: String {
        switch self {
        case .idle:
            return "sun.max"
        case .active(.displayAndSystem):
            return "sun.max.fill"
        case .active(.systemOnly):
            return "sun.horizon.fill"
        case .pausedByBatteryGuard:
            return "pause.circle"
        case .error:
            return "exclamationmark.triangle.fill"
        }
    }

    /// Human-readable tooltip and accessibility description for this visual state.
    public var toolTip: String {
        switch self {
        case .idle:
            return "StayLit: Idle"
        case .active(.displayAndSystem):
            return "StayLit: Keeping Display & System Awake"
        case .active(.systemOnly):
            return "StayLit: Keeping System Awake (Display May Sleep)"
        case .pausedByBatteryGuard(.onBatteryPower):
            return "StayLit: Paused by Battery Guard (AC only)"
        case .pausedByBatteryGuard(.lowBattery(let current, let threshold)):
            return "StayLit: Paused by Battery Guard (\(current)% ≤ \(threshold)%)"
        case .error(let message):
            return "StayLit: Assertion Error — \(message)"
        }
    }

    /// Resolves the UI-facing state from desired engine state, actual held assertion, and error.
    public static func resolve(
        effectiveState: EffectiveState,
        heldAssertionMode: SleepMode?,
        lastAssertionError: String?
    ) -> MenuBarVisualState {
        if let error = lastAssertionError {
            return .error(message: error)
        }
        if case .pausedByBatteryGuard(let reason, _) = effectiveState {
            return .pausedByBatteryGuard(reason)
        }
        if case .active = effectiveState, let heldMode = heldAssertionMode {
            return .active(heldMode)
        }
        return .idle
    }
}
