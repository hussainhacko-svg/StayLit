import Foundation
import ServiceManagement

enum LaunchAtLoginState: Equatable {
    case enabled
    case disabled
    case requiresApproval
    case unavailable(String)
}

@MainActor
final class LaunchAtLoginManager {
    private let isBundledApp: Bool

    init(bundleURL: URL = Bundle.main.bundleURL) {
        self.isBundledApp = bundleURL.pathExtension == "app"
    }

    func currentState() -> LaunchAtLoginState {
        guard isBundledApp else {
            return .unavailable("Available when running bundled StayLit.app")
        }

        switch SMAppService.mainApp.status {
        case .enabled:
            return .enabled
        case .requiresApproval:
            return .requiresApproval
        case .notRegistered, .notFound:
            return .disabled
        @unknown default:
            return .disabled
        }
    }

    func setEnabled(_ enabled: Bool) throws {
        guard isBundledApp else {
            throw LaunchAtLoginError.unbundledApp
        }

        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    func openSystemSettingsLoginItems() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

private enum LaunchAtLoginError: LocalizedError {
    case unbundledApp

    var errorDescription: String? {
        switch self {
        case .unbundledApp:
            return "Launch at Login requires running the bundled StayLit.app."
        }
    }
}
