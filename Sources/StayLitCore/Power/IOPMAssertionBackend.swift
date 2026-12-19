import Foundation
import IOKit.pwr_mgt

/// Low-level abstraction over `IOPMAssertionCreateWithName` and `IOPMAssertionRelease`.
public protocol IOPMAssertionBackend: Sendable {
    /// Creates an enabled power assertion and returns its `IOPMAssertionID`.
    func createAssertion(type: String, reason: String) throws -> UInt32

    /// Releases the power assertion identified by `id`.
    func releaseAssertion(id: UInt32)
}

/// Public IOKit implementation of `IOPMAssertionBackend`.
public struct SystemIOPMAssertionBackend: IOPMAssertionBackend {
    /// Creates a backend backed by public IOKit power management calls.
    public init() {}

    /// Creates an enabled assertion using `IOPMAssertionCreateWithName`.
    public func createAssertion(type: String, reason: String) throws -> UInt32 {
        var assertionID: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(
            type as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &assertionID
        )
        guard result == kIOReturnSuccess else {
            throw PowerAssertionError.createFailed(code: result)
        }
        return assertionID
    }

    /// Releases the given assertion using `IOPMAssertionRelease`.
    public func releaseAssertion(id: UInt32) {
        _ = IOPMAssertionRelease(id)
    }
}
