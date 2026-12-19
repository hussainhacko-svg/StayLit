import Foundation

/// Rule that keeps the Mac awake while a specific application is running.
public struct AppRule: Sendable, Equatable, Hashable, Codable, Identifiable {
    /// Bundle identifier of the watched application.
    public let bundleIdentifier: String

    /// Human-readable display name of the application.
    public var displayName: String

    /// Whether this rule is currently active.
    public var isEnabled: Bool

    /// Optional sleep mode override used when this rule triggers StayLit.
    public var sleepModeOverride: SleepMode?

    /// Stable identifier matching `bundleIdentifier`.
    public var id: String { bundleIdentifier }

    /// Creates an app rule for the given bundle identifier.
    public init(
        bundleIdentifier: String,
        displayName: String,
        isEnabled: Bool = true,
        sleepModeOverride: SleepMode? = nil
    ) {
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
        self.isEnabled = isEnabled
        self.sleepModeOverride = sleepModeOverride
    }
}
