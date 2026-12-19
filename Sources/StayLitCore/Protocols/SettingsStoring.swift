import Foundation

/// Persistence boundary for loading and saving StayLit user settings.
@MainActor
public protocol SettingsStoring: AnyObject {
    /// Loads persisted settings, returning defaults when none exist or stored data is invalid.
    ///
    /// Implementations must not write to disk during `load()`.
    func load() -> StayLitSettings

    /// Saves updated settings when they differ from the last loaded or saved value.
    func save(_ settings: StayLitSettings)
}
