import Foundation

/// Errors thrown while managing macOS power assertions.
public enum PowerAssertionError: Error, LocalizedError, Sendable, Equatable {
    /// `IOPMAssertionCreateWithName` returned a non-zero IOKit status code.
    case createFailed(code: Int32)

    /// Human-readable description of the failure.
    public var errorDescription: String? {
        switch self {
        case .createFailed(let code):
            return "Failed to create power assertion (IOKit error \(code))."
        }
    }
}
