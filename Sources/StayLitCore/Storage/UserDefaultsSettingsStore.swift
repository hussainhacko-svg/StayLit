import Foundation

/// `UserDefaults`-backed settings store that avoids redundant disk writes.
@MainActor
public final class UserDefaultsSettingsStore: SettingsStoring {
    /// Default `UserDefaults` key used to persist encoded `StayLitSettings`.
    public static let defaultKey = "StayLit.settings.v1"

    private let userDefaults: UserDefaults
    private let key: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var lastKnownSettings: StayLitSettings?

    /// Creates a settings store backed by `userDefaults` and `key`.
    public init(
        userDefaults: UserDefaults = .standard,
        key: String = UserDefaultsSettingsStore.defaultKey
    ) {
        self.userDefaults = userDefaults
        self.key = key
    }

    /// Reads persisted settings without writing back defaults on missing or corrupt data.
    public func load() -> StayLitSettings {
        guard let data = userDefaults.data(forKey: key),
              let decoded = try? decoder.decode(StayLitSettings.self, from: data) else {
            let defaults = StayLitSettings()
            lastKnownSettings = defaults
            return defaults
        }
        lastKnownSettings = decoded
        return decoded
    }

    /// Persists `settings` only when it differs from the last known value.
    public func save(_ settings: StayLitSettings) {
        guard settings != lastKnownSettings else {
            return
        }
        guard let data = try? encoder.encode(settings) else {
            return
        }
        userDefaults.set(data, forKey: key)
        lastKnownSettings = settings
    }
}
