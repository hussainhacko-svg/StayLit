import Foundation
import Testing
@testable import StayLitCore

@Suite("UserDefaultsSettingsStore")
@MainActor
struct UserDefaultsSettingsStoreTests {
    private func makeIsolatedDefaults() -> (UserDefaults, String) {
        let suiteName = "StayLitTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return (defaults, suiteName)
    }

    @Test("Empty store returns defaults without writing to UserDefaults")
    func emptyStoreReturnsDefaultsWithoutWriting() {
        let (defaults, suiteName) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let key = "test.settings"
        let store = UserDefaultsSettingsStore(userDefaults: defaults, key: key)

        let loaded = store.load()
        #expect(loaded == StayLitSettings())
        #expect(defaults.object(forKey: key) == nil)
    }

    @Test("Round-trips custom sleep mode, app rules, and battery guard settings")
    func roundTripsSettings() {
        let (defaults, suiteName) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let key = "test.settings"
        let store = UserDefaultsSettingsStore(userDefaults: defaults, key: key)
        _ = store.load()

        let expected = StayLitSettings(
            sleepMode: .systemOnly,
            appRules: [
                AppRule(
                    bundleIdentifier: "com.apple.dt.Xcode",
                    displayName: "Xcode",
                    isEnabled: true,
                    sleepModeOverride: .displayAndSystem
                ),
                AppRule(
                    bundleIdentifier: "com.example.Helper",
                    displayName: "Helper",
                    isEnabled: false,
                    sleepModeOverride: nil
                )
            ],
            batteryGuard: BatteryGuardConfig(
                isEnabled: true,
                pauseOnBatteryPower: true,
                minimumBatteryPercentage: 150
            )
        )

        store.save(expected)

        let reloadedStore = UserDefaultsSettingsStore(userDefaults: defaults, key: key)
        let loaded = reloadedStore.load()
        #expect(loaded == expected)
        #expect(loaded.batteryGuard.minimumBatteryPercentage == 100)
    }

    @Test("Corrupt stored data gracefully returns defaults without mutating storage")
    func corruptDataReturnsDefaultsWithoutMutating() {
        let (defaults, suiteName) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let key = "test.settings"
        let corrupt = Data("not-valid-json".utf8)
        defaults.set(corrupt, forKey: key)

        let store = UserDefaultsSettingsStore(userDefaults: defaults, key: key)
        #expect(store.load() == StayLitSettings())
        #expect(defaults.data(forKey: key) == corrupt)
    }

    @Test("Saving identical settings skips redundant writes")
    func skipsRedundantWrites() {
        let (defaults, suiteName) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let key = "test.settings"
        let store = UserDefaultsSettingsStore(userDefaults: defaults, key: key)

        // After loading defaults, saving defaults should not write anything.
        let initial = store.load()
        store.save(initial)
        #expect(defaults.object(forKey: key) == nil)

        // After saving a change, removing the underlying key externally lets us verify
        // that re-saving the exact same value performs no write.
        let changed = StayLitSettings(sleepMode: .systemOnly)
        store.save(changed)
        #expect(defaults.data(forKey: key) != nil)

        defaults.removeObject(forKey: key)
        store.save(changed)
        #expect(defaults.object(forKey: key) == nil)

        // Saving a genuinely different value writes again.
        store.save(StayLitSettings(sleepMode: .displayAndSystem))
        #expect(defaults.data(forKey: key) != nil)
    }
}
