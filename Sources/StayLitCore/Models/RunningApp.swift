import Foundation

/// A single running instance of an application.
///
/// Instances are identified by process as well as bundle identifier, so quitting one copy of an
/// app does not hide other copies that are still running.
public struct RunningApp: Sendable, Equatable, Hashable {
    /// Bundle identifier of the application.
    public let bundleIdentifier: String

    /// Process identifier (`pid_t`) of this instance.
    public let processIdentifier: Int32

    /// Creates a running application instance.
    public init(bundleIdentifier: String, processIdentifier: Int32) {
        self.bundleIdentifier = bundleIdentifier
        self.processIdentifier = processIdentifier
    }
}
