import Foundation
import ServiceManagement
import NotchMonitorCore

/// Encapsulates macOS `SMAppService.mainApp` login-item registration strictly inside the App layer (F-10.4, F-5.1).
/// Never auto-registers on launch; only changes registration when the user explicitly toggles it.
@MainActor
final class LaunchAtLoginController {
    /// Launch-at-login via `SMAppService.mainApp` is only supported when running as a bundled `.app`.
    var isAvailable: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    func currentStatus() -> LaunchAtLoginStatus {
        guard isAvailable else {
            return .unavailable
        }
        return Self.mapStatus(SMAppService.mainApp.status)
    }

    func toggle() -> LaunchAtLoginOutcome {
        guard isAvailable else {
            return LaunchAtLoginPolicy.evaluate(
                targetEnabled: true,
                resultingStatus: .unavailable
            )
        }

        let current = currentStatus()
        let targetEnabled = (current != .enabled)

        do {
            if targetEnabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            return LaunchAtLoginPolicy.evaluate(
                targetEnabled: targetEnabled,
                resultingStatus: currentStatus(),
                errorDescription: error.localizedDescription
            )
        }

        return LaunchAtLoginPolicy.evaluate(
            targetEnabled: targetEnabled,
            resultingStatus: currentStatus()
        )
    }

    func openSystemSettingsLoginItems() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private static func mapStatus(_ status: SMAppService.Status) -> LaunchAtLoginStatus {
        switch status {
        case .enabled:
            return .enabled
        case .requiresApproval:
            return .requiresApproval
        case .notRegistered, .notFound:
            return .notRegistered
        @unknown default:
            return .notRegistered
        }
    }
}
