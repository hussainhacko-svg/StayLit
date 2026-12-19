import Foundation

/// Persisted user preferences for StayLit.
public struct StayLitSettings: Sendable, Equatable, Codable {
    /// Default sleep mode used for manual triggers and app rules without an override.
    public var sleepMode: SleepMode

    /// Configured per-app rules.
    public var appRules: [AppRule]

    /// Battery Guard safety-brake configuration.
    public var batteryGuard: BatteryGuardConfig

    /// Creates a settings value with default preferences.
    public init(
        sleepMode: SleepMode = .displayAndSystem,
        appRules: [AppRule] = [],
        batteryGuard: BatteryGuardConfig = BatteryGuardConfig()
    ) {
        self.sleepMode = sleepMode
        self.appRules = appRules
        self.batteryGuard = batteryGuard
    }
}
