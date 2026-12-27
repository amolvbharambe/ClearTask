import Foundation
import ServiceManagement

struct LoginItemStatusSnapshot {
    let label: String
    let isRegistered: Bool
    let needsApproval: Bool
    let note: String
}

/// Manages opt-in "Start at Login" strictly via Apple's macOS 13+ SMAppService.
/// Strictly OFF by default, zero admin passwords, zero LaunchAgent plist hacks.
enum LoginItemHelper {
    static func currentStatus() -> LoginItemStatusSnapshot {
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            return LoginItemStatusSnapshot(
                label: "Unavailable (not launched as .app)",
                isRegistered: false,
                needsApproval: false,
                note: "Run the packaged ClearTask .app bundle to enable Start at Login."
            )
        }
        switch SMAppService.mainApp.status {
        case .enabled:
            return LoginItemStatusSnapshot(
                label: "Enabled",
                isRegistered: true,
                needsApproval: false,
                note: "ClearTask will launch automatically when you sign in."
            )
        case .requiresApproval:
            return LoginItemStatusSnapshot(
                label: "Requires Approval",
                isRegistered: true,
                needsApproval: true,
                note: "Open System Settings → General → Login Items to approve ClearTask."
            )
        case .notRegistered:
            return LoginItemStatusSnapshot(
                label: "Off",
                isRegistered: false,
                needsApproval: false,
                note: "Off by default. Toggle ON only if you want ClearTask watching sleep drain automatically."
            )
        case .notFound:
            return LoginItemStatusSnapshot(
                label: "Not Found",
                isRegistered: false,
                needsApproval: false,
                note: "Move the .app bundle into /Applications before enabling Start at Login."
            )
        @unknown default:
            return LoginItemStatusSnapshot(
                label: "Unknown",
                isRegistered: false,
                needsApproval: false,
                note: "Could not read macOS Login Item status."
            )
        }
    }

    static func setEnabled(_ enabled: Bool) -> (ok: Bool, status: LoginItemStatusSnapshot, message: String) {
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            let s = currentStatus()
            return (false, s, s.note)
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            let updated = currentStatus()
            let msg = enabled
                ? (updated.needsApproval
                    ? "Registered — please approve ClearTask in System Settings → General → Login Items."
                    : "Start at Login enabled for \(AppInfo.versionDisplay). Note: re-enable once after upgrading to a renamed versioned .app.")
                : "Start at Login turned off."
            return (true, updated, msg)
        } catch {
            let updated = currentStatus()
            return (false, updated, "macOS could not update Start at Login: \(error.localizedDescription)")
        }
    }
}
