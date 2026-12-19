import Foundation

/// Pure state machine and rule resolver for StayLit.
///
/// Precedence rules:
/// 1. Battery Guard is the highest-priority safety brake when unplugged.
/// 2. Manual/timed Keep-Awake and enabled running App Rules combine with logical OR.
/// 3. When multiple triggers are active, the strongest `SleepMode` wins (`.displayAndSystem` over `.systemOnly`).
public struct StayLitEngine: Sendable, Equatable {
    /// Default sleep mode applied to manual triggers and app rules without an override.
    public private(set) var sleepMode: SleepMode

    /// Current manual trigger state.
    public private(set) var manualTrigger: ManualTrigger

    /// Configured per-app rules.
    public private(set) var appRules: [AppRule]

    /// Application instances currently known to be running.
    public private(set) var runningApps: Set<RunningApp>

    /// Battery Guard safety-brake configuration.
    public private(set) var batteryGuard: BatteryGuardConfig

    /// Latest power source snapshot.
    public private(set) var powerState: PowerState

    /// Creates a StayLit engine with optional initial state.
    public init(
        sleepMode: SleepMode = .displayAndSystem,
        manualTrigger: ManualTrigger = .off,
        appRules: [AppRule] = [],
        runningApps: Set<RunningApp> = [],
        batteryGuard: BatteryGuardConfig = BatteryGuardConfig(),
        powerState: PowerState = .acPower
    ) {
        self.sleepMode = sleepMode
        self.manualTrigger = manualTrigger
        self.appRules = appRules
        self.runningApps = runningApps
        self.batteryGuard = batteryGuard
        self.powerState = powerState
    }

    /// Evaluates the current effective state at `now` without mutating stored state.
    public func evaluate(at now: Date) -> EffectiveState {
        let effectiveManual: ManualTrigger
        switch manualTrigger {
        case .timed(let expiresAt) where now >= expiresAt:
            effectiveManual = .off
        default:
            effectiveManual = manualTrigger
        }

        let runningBundleIdentifiers = Set(runningApps.map(\.bundleIdentifier))
        let matchingApps = appRules
            .filter { $0.isEnabled && runningBundleIdentifiers.contains($0.bundleIdentifier) }
            .sorted { lhs, rhs in
                let comparison = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
                if comparison != .orderedSame {
                    return comparison == .orderedAscending
                }
                return lhs.bundleIdentifier < rhs.bundleIdentifier
            }

        let triggers = ActiveTriggers(manual: effectiveManual, matchingApps: matchingApps)
        guard triggers.isAnyActive else {
            return .idle
        }

        if let pauseReason = batteryGuardPauseReason() {
            return .pausedByBatteryGuard(reason: pauseReason, suppressedTriggers: triggers)
        }

        var resolvedMode: SleepMode?
        if effectiveManual.isActive {
            resolvedMode = sleepMode
        }
        for app in matchingApps {
            let candidate = app.sleepModeOverride ?? sleepMode
            resolvedMode = resolvedMode.map { SleepMode.strongest($0, candidate) } ?? candidate
        }

        return .active(mode: resolvedMode ?? sleepMode, triggers: triggers)
    }

    /// Builds a concise human-readable IOKit assertion reason string for the given triggers.
    public func assertionReason(for triggers: ActiveTriggers) -> String {
        var parts: [String] = []

        switch triggers.manual {
        case .off:
            break
        case .indefinite:
            parts.append("Manual keep-awake")
        case .timed:
            parts.append("Timed keep-awake")
        }

        if let firstApp = triggers.matchingApps.first {
            if triggers.matchingApps.count == 1 {
                parts.append("Watching \(firstApp.displayName)")
            } else {
                parts.append("Watching \(firstApp.displayName) +\(triggers.matchingApps.count - 1)")
            }
        }

        if parts.isEmpty {
            return "StayLit: Active keep-awake"
        }
        return "StayLit: \(parts.joined(separator: ", "))"
    }

    /// Activates manual Keep-Awake for the requested duration relative to `now`.
    public mutating func startManual(duration: KeepAwakeDuration, at now: Date) {
        switch duration {
        case .indefinite:
            manualTrigger = .indefinite
        case .minutes(let minutes):
            if minutes <= 0 {
                manualTrigger = .off
            } else {
                manualTrigger = .timed(expiresAt: now.addingTimeInterval(TimeInterval(minutes) * 60))
            }
        }
    }

    /// Stops manual Keep-Awake.
    public mutating func stopManual() {
        manualTrigger = .off
    }

    /// Toggles manual Keep-Awake off if active, or starts it with `defaultDuration` if inactive.
    public mutating func toggleManual(defaultDuration: KeepAwakeDuration = .indefinite, at now: Date) {
        expireTimerIfNeeded(at: now)
        if manualTrigger.isActive {
            manualTrigger = .off
        } else {
            startManual(duration: defaultDuration, at: now)
        }
    }

    /// Clears a timed manual trigger if its expiration deadline has been reached.
    ///
    /// - Returns: `true` if a timer expired and was cleared.
    @discardableResult
    public mutating func expireTimerIfNeeded(at now: Date) -> Bool {
        if case .timed(let expiresAt) = manualTrigger, now >= expiresAt {
            manualTrigger = .off
            return true
        }
        return false
    }

    /// Updates the default sleep mode.
    public mutating func setSleepMode(_ mode: SleepMode) {
        sleepMode = mode
    }

    /// Replaces the configured app rules.
    public mutating func setAppRules(_ rules: [AppRule]) {
        appRules = rules
    }

    /// Replaces the set of currently running application instances.
    public mutating func setRunningApps(_ apps: Set<RunningApp>) {
        runningApps = apps
    }

    /// Records that an application instance launched. Reporting the same instance again has no effect.
    public mutating func appDidLaunch(_ app: RunningApp) {
        runningApps.insert(app)
    }

    /// Records that an application instance terminated. Other instances of the same app keep running.
    public mutating func appDidTerminate(_ app: RunningApp) {
        runningApps.remove(app)
    }

    /// Updates Battery Guard settings.
    public mutating func setBatteryGuard(_ config: BatteryGuardConfig) {
        batteryGuard = config
    }

    /// Updates the latest power source snapshot.
    public mutating func updatePowerState(_ state: PowerState) {
        powerState = state
    }

    private func batteryGuardPauseReason() -> BatteryGuardPauseReason? {
        guard batteryGuard.isEnabled, !powerState.isOnACPower else {
            return nil
        }
        if batteryGuard.pauseOnBatteryPower {
            return .onBatteryPower
        }
        if let threshold = batteryGuard.minimumBatteryPercentage,
           let current = powerState.batteryPercentage,
           current <= threshold {
            return .lowBattery(current: current, threshold: threshold)
        }
        return nil
    }
}
