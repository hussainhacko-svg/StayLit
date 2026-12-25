import Foundation

/// `UserDefaults` that keeps values in memory, so tests never leave files in `~/Library/Preferences`.
///
/// Removing a real suite's persistent domain still leaves an empty plist behind.
final class InMemoryUserDefaults: UserDefaults, @unchecked Sendable {
    private var values: [String: Any] = [:]

    override func object(forKey defaultName: String) -> Any? {
        values[defaultName]
    }

    override func data(forKey defaultName: String) -> Data? {
        values[defaultName] as? Data
    }

    override func set(_ value: Any?, forKey defaultName: String) {
        values[defaultName] = value
    }

    override func removeObject(forKey defaultName: String) {
        values[defaultName] = nil
    }
}
