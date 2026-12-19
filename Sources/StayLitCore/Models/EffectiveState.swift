import Foundation

/// Reason why Battery Guard is currently pausing StayLit.
public enum BatteryGuardPauseReason: Sendable, Equatable, Hashable {
    /// Paused because the Mac is running on battery power and AC-only mode is enabled.
    case onBatteryPower

    /// Paused because battery percentage dropped to or below the configured threshold while unplugged.
    case lowBattery(current: Int, threshold: Int)
}

/// Triggers currently requesting StayLit to stay awake.
public struct ActiveTriggers: Sendable, Equatable, Hashable {
    /// Active manual trigger state (`.off` if manual Keep-Awake is not active).
    public let manual: ManualTrigger

    /// Enabled app rules whose target apps are currently running, sorted deterministically.
    public let matchingApps: [AppRule]

    /// Whether at least one trigger is active.
    public var isAnyActive: Bool {
        manual.isActive || !matchingApps.isEmpty
    }

    /// Creates an active-triggers summary.
    public init(manual: ManualTrigger, matchingApps: [AppRule]) {
        self.manual = manual
        self.matchingApps = matchingApps
    }
}

/// Resolved effective state of StayLit produced by `StayLitEngine`.
public enum EffectiveState: Sendable, Equatable, Hashable {
    /// No triggers are active; no power assertion should be held.
    case idle

    /// At least one trigger is active and Battery Guard allows staying awake.
    case active(mode: SleepMode, triggers: ActiveTriggers)

    /// At least one trigger is active, but Battery Guard has paused assertion holding.
    case pausedByBatteryGuard(reason: BatteryGuardPauseReason, suppressedTriggers: ActiveTriggers)

    /// Power assertion mode that should currently be held, or `nil` when idle or paused.
    public var desiredAssertionMode: SleepMode? {
        if case .active(let mode, _) = self {
            return mode
        }
        return nil
    }

    /// Whether StayLit is actively preventing sleep.
    public var isActive: Bool {
        if case .active = self {
            return true
        }
        return false
    }

    /// Whether StayLit is paused by Battery Guard.
    public var isPausedByBatteryGuard: Bool {
        if case .pausedByBatteryGuard = self {
            return true
        }
        return false
    }
}
