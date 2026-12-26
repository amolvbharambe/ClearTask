import AppKit
import Foundation

enum ProcessCatalog {
    static let protectedExactNames: Set<String> = [
        "kernel_task",
        "launchd",
        "WindowServer",
        "loginwindow",
        "logd",
        "opendirectoryd",
        "notifyd",
        "distnoted",
        "cfprefsd",
        "trustd",
        "tccd",
        "securityd",
        "syspolicyd",
        "coreaudiod",
        "coreservicesd",
        "fseventsd",
        "diskarbitrationd",
        "powerd",
        "configd",
        "UserEventAgent",
        "runningboardd",
        "watchdogd",
        "thermald",
        "airportd",
        "bluetoothd",
        "SystemUIServer",
        "Dock",
        "ControlCenter",
        "NotificationCenter",
        "Finder"
    ]

    static let friendlyDescriptions: [String: String] = [
        "kernel_task": "Core macOS engine. High CPU here often means your Mac is keeping itself cool.",
        "launchd": "Starts and keeps macOS services running behind the scenes.",
        "windowserver": "Draws every window, animation, and icon on your screen. Never stop this.",
        "loginwindow": "Manages your macOS sign-in session and screen lock.",
        "finder": "Shows your Desktop, folders, and files.",
        "dock": "Runs the app bar at the bottom of your screen and Mission Control.",
        "controlcenter": "Runs the quick Wi-Fi, Sound, and Brightness panel in your menu bar.",
        "notificationcenter": "Displays pop-up banners and widgets.",
        "systemuiserver": "Displays Apple's built-in menu bar icons.",
        "coreaudiod": "Handles all speakers, headphones, and microphone sound on your Mac.",
        "bluetoothd": "Connects AirPods, wireless mice, keyboards, and speakers.",
        "airportd": "Manages Wi-Fi scanning and connections.",
        "mds": "Spotlight search coordinator that indexes files for fast searching.",
        "mds_stores": "Spotlight search database builder — can spike briefly after big updates or downloads.",
        "mdworker": "Spotlight helper reading new files so you can search inside them later.",
        "mdworker_shared": "Spotlight helper reading new files for quick search results.",
        "backupd": "Time Machine backup job saving copies of your files.",
        "photoanalysisd": "Scans your Photos library while idle to recognize faces, scenes, and Memories.",
        "mediaanalysisd": "Analyzes photos and videos locally for Live Text and Visual Look Up.",
        "cloudd": "Syncs iCloud Drive, Notes, and app data quietly in the background.",
        "bird": "iCloud Drive file sync helper.",
        "photolibraryd": "Keeps your Apple Photos library up to date.",
        "cfprefsd": "Saves and reads app preference settings quickly.",
        "trustd": "Checks security certificates for safe apps and websites.",
        "tccd": "Enforces macOS privacy permissions (Camera, Microphone, Files, Notifications).",
        "securityd": "Protects Keychain passwords and security checks.",
        "syspolicyd": "Checks newly downloaded apps for Gatekeeper safety.",
        "installd": "Installs macOS or App Store software updates.",
        "softwareupdated": "Checks for macOS system updates in the background.",
        "windowmanager": "Handles Stage Manager and window grouping on modern macOS.",
        "powerd": "Manages sleep, wake, battery health, and power saving.",
        "diskarbitrationd": "Connects and ejects USB drives, SD cards, and disk images.",
        "fseventsd": "Watches file changes so backups, Finder, and Spotlight stay accurate.",
        "logd": "Records macOS diagnostic logs quietly.",
        "spotlight": "Runs the Cmd + Space quick search bar.",
        "siri": "Apple's voice assistant helper.",
        "reportcrash": "Gathers crash details if an app closes unexpectedly.",
        "google chrome": "Web browser — expand to see individual tabs and website helpers.",
        "safari": "Apple's web browser — expand to see website tab helpers.",
        "firefox": "Web browser — expand to see open tab processes.",
        "arc": "Web browser — expand to see website tab helpers.",
        "microsoft edge": "Web browser — expand to see open tab processes.",
        "brave browser": "Web browser — expand to see open tab processes.",
        "slack": "Team chat app (built on Electron, uses helper tasks for calls and rendering).",
        "discord": "Voice and text chat app.",
        "microsoft teams": "Work chat and video meeting app.",
        "zoom.us": "Video meetings app — high CPU/Power Drain during camera/screen sharing is normal.",
        "visual studio code": "Code editor — expand to see language extensions and helper processes.",
        "code": "Code editor — expand to see language extensions and helper processes.",
        "xcode": "Apple developer app — indexing and compiling projects can use heavy CPU.",
        "mail": "Apple Mail email client.",
        "messages": "Apple Messages / iMessage app.",
        "music": "Apple Music player.",
        "spotify": "Music streaming app.",
        "photos": "Apple Photos viewer and editor.",
        "notes": "Apple Notes app.",
        "cleartask": "This app — keeping an eye on your Mac cleanly and offline."
    ]

    static func isProtectedSystem(name: String, path: String, pid: Int32) -> Bool {
        if pid <= 1 { return true }
        if protectedExactNames.contains(name) { return true }
        let lower = name.lowercased()
        if lower == "kernel_task" || lower == "launchd" || lower == "windowserver" { return true }
        if path.hasPrefix("/System/Library/CoreServices/Finder.app") ||
           path.hasPrefix("/System/Library/CoreServices/Dock.app") ||
           path.hasPrefix("/System/Library/CoreServices/ControlCenter.app") ||
           path.hasPrefix("/System/Library/CoreServices/loginwindow.app") ||
           path.hasPrefix("/System/Library/PrivateFrameworks/SkyLight.framework") {
            return true
        }
        return false
    }

    static func classifyCategory(
        name: String,
        path: String,
        uid: UInt32,
        isRegularGUIApp: Bool,
        isProtected: Bool
    ) -> ProcessCategory {
        if isRegularGUIApp {
            // Core macOS UI pieces stay categorized clearly as system unless user expects Finder
            if name == "WindowServer" || name == "loginwindow" || name == "Dock" ||
               name == "ControlCenter" || name == "SystemUIServer" || name == "NotificationCenter" {
                return .system
            }
            return .apps
        }
        if isProtected || uid == 0 ||
           path.hasPrefix("/System/") ||
           path.hasPrefix("/usr/libexec/") ||
           path.hasPrefix("/usr/sbin/") ||
           path.hasPrefix("/sbin/") {
            // If it lives inside /System/Applications/, treat as user app
            if path.hasPrefix("/System/Applications/") {
                return .apps
            }
            return .system
        }
        if path.hasPrefix("/Applications/") || path.hasPrefix("/Users/") && path.contains(".app/") {
            // Helpers inside a user .app bundle belong with Background unless grouped with parent
            return .background
        }
        return .background
    }

    static func extractAppBundleURL(from executablePath: String) -> URL? {
        guard !executablePath.isEmpty else { return nil }
        // Find outermost .app bundle (so "Google Chrome Helper (Renderer).app" inside
        // "Google Chrome.app/Contents/Frameworks/..." maps back to "Google Chrome.app").
        let range = executablePath.range(of: ".app/")
        if let range = range {
            let rootPath = String(executablePath[..<range.upperBound]).dropLast()
            return URL(fileURLWithPath: String(rootPath))
        }
        if executablePath.hasSuffix(".app") {
            return URL(fileURLWithPath: executablePath)
        }
        return nil
    }

    static func friendlyDisplayName(
        rawName: String,
        bundleURL: URL?,
        runningAppName: String?
    ) -> String {
        if let runningAppName = runningAppName, !runningAppName.isEmpty {
            return runningAppName
        }
        if let bundleURL = bundleURL {
            let name = bundleURL.deletingPathExtension().lastPathComponent
            if !name.isEmpty { return name }
        }
        // Friendly labels for well-known cryptic UNIX names
        switch rawName.lowercased() {
        case "kernel_task": return "macOS Core (kernel_task)"
        case "windowserver": return "Screen Renderer (WindowServer)"
        case "launchd": return "System Starter (launchd)"
        case "mds", "mds_stores", "mdworker", "mdworker_shared": return "Spotlight Search Helper"
        case "backupd": return "Time Machine Backup"
        case "coreaudiod": return "Audio Engine"
        case "bluetoothd": return "Bluetooth Service"
        case "airportd": return "Wi-Fi Service"
        case "cloudd", "bird": return "iCloud Sync Helper"
        case "photoanalysisd": return "Photos Face & Scene Analysis"
        case "mediaanalysisd": return "Photos & Video Smart Analysis"
        case "softwareupdated": return "macOS Update Checker"
        case "installd": return "App & System Installer"
        case "tccd": return "Privacy Permissions Guard"
        case "trustd": return "Security Certificate Checker"
        case "syspolicyd": return "Gatekeeper Safety Checker"
        case "powerd": return "Power & Battery Manager"
        case "fseventsd": return "File Change Watcher"
        case "diskarbitrationd": return "Drive & USB Manager"
        default:
            return rawName
        }
    }

    static func explanation(for name: String, displayName: String, category: ProcessCategory, isProtected: Bool) -> String {
        let lowerName = name.lowercased()
        let lowerDisplay = displayName.lowercased()

        if let exact = friendlyDescriptions[lowerDisplay] {
            return exact
        }
        if let exact = friendlyDescriptions[lowerName] {
            return exact
        }
        if lowerName.contains("webkit") || lowerDisplay.contains("safari") {
            return "Safari website tab helper running web page scripts safely in isolation."
        }
        if lowerName.contains("chrome") && lowerName.contains("helper") {
            return "Google Chrome tab, extension, or graphics helper."
        }
        if lowerName.contains("electron") || lowerName.contains("helper (renderer)") {
            return "Helper drawing windows or running scripts inside a desktop app."
        }
        if lowerName.contains("helper") {
            return "Support task working quietly alongside its main app."
        }
        if lowerName.contains("update") || lowerName.contains("updater") {
            return "Background updater checking for newer versions of an installed app."
        }
        if isProtected {
            return "Core macOS system service — leave running so your Mac stays stable."
        }
        switch category {
        case .apps:
            return "Everyday app you can open, switch to, or quit gently whenever you finish using it."
        case .background:
            return "Background helper running without its own Dock window (sync, updater, or app extension)."
        case .system:
            return "Built-in macOS background service managed automatically by Apple."
        }
    }

    static func startupExplanation(label: String, program: String) -> String {
        let lower = (label + " " + program).lowercased()
        if lower.contains("google") { return "Google software updater or helper (such as Chrome or Drive)." }
        if lower.contains("microsoft") || lower.contains("office") || lower.contains("teams") {
            return "Microsoft app updater or background helper."
        }
        if lower.contains("adobe") { return "Adobe Creative Cloud sync or updater helper." }
        if lower.contains("dropbox") { return "Dropbox file sync helper running at login." }
        if lower.contains("zoom") { return "Zoom video meetings helper or updater." }
        if lower.contains("spotify") { return "Spotify startup launcher helper." }
        if lower.contains("slack") { return "Slack chat app helper." }
        if lower.contains("docker") { return "Docker container runtime helper." }
        if lower.contains("homebrew") || lower.contains("brew") { return "Developer tool service installed through Homebrew." }
        if lower.contains("vpn") || lower.contains("wireguard") || lower.contains("tailscale") || lower.contains("cisco") || lower.contains("zscaler") {
            return "Network or VPN security helper configured to start automatically."
        }
        if lower.contains("logitech") || lower.contains("razer") || lower.contains("wacom") {
            return "Driver/helper for an external mouse, keyboard, or drawing tablet."
        }
        if lower.contains("1password") || lower.contains("bitwarden") || lower.contains("lastpass") {
            return "Password manager helper enabling quick autofill and browser integration."
        }
        if lower.contains("raycast") || lower.contains("alfred") {
            return "Productivity launcher shortcut helper running at login."
        }
        if lower.contains("onedrive") || lower.contains("synology") || lower.contains("backblaze") {
            return "Cloud backup or file sync helper keeping folders up to date."
        }
        if lower.contains("notion") || lower.contains("figma") || lower.contains("postman") || lower.contains("jetbrains") {
            return "Desktop app helper or auto-updater for work/developer tools."
        }
        if lower.contains("ollama") || lower.contains("github") {
            return "Local developer or AI runtime helper service."
        }
        if lower.contains("bartender") || lower.contains("rectangle") || lower.contains("karabiner") || lower.contains("setapp") {
            return "Mac utility helper managing window layout, menu bar, or keyboard shortcuts."
        }
        if lower.contains("crowdstrike") || lower.contains("sentinel") || lower.contains("malwarebytes") || lower.contains("defender") {
            return "Endpoint security helper — leave enabled if managed by your organization."
        }
        if lower.contains("apple") { return "Built-in Apple background service." }
        return "Third-party background helper configured via a launch .plist file."
    }

    struct LookupEntry {
        let query: String
        let friendlyName: String
        let safeAdvice: String
        let explanation: String
        let isProtected: Bool
    }

    static func lookupProcess(_ rawQuery: String) -> LookupEntry? {
        let q = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return nil }

        // Exact key match first
        if let desc = friendlyDescriptions[q] {
            let protected = protectedExactNames.contains { $0.lowercased() == q }
            let friendly = friendlyDisplayName(rawName: q, bundleURL: nil, runningAppName: nil)
            return LookupEntry(
                query: rawQuery,
                friendlyName: friendly,
                safeAdvice: protected ? "Leave alone (Core macOS service)" : "Safe to review — quit gently if not needed",
                explanation: desc,
                isProtected: protected
            )
        }

        // Substring match against known catalog
        if let match = friendlyDescriptions.first(where: { $0.key.contains(q) || $0.value.lowercased().contains(q) }) {
            let protected = protectedExactNames.contains { $0.lowercased() == match.key }
            let friendly = friendlyDisplayName(rawName: match.key, bundleURL: nil, runningAppName: nil)
            return LookupEntry(
                query: rawQuery,
                friendlyName: friendly,
                safeAdvice: protected ? "Leave alone (Core macOS service)" : "Usually safe to inspect or quit gently",
                explanation: match.value,
                isProtected: protected
            )
        }

        return LookupEntry(
            query: rawQuery,
            friendlyName: rawQuery,
            safeAdvice: "Inspect first before quitting",
            explanation: "Not in ClearTask's built-in quick dictionary yet. Find it in Apps & Tasks and click Show in Finder to check its folder and developer icon.",
            isProtected: false
        )
    }
}

final class AppIconCache {
    static let shared = AppIconCache()
    private var cache: [String: NSImage] = [:]
    private let lock = NSLock()

    private init() {}

    func icon(for bundleURL: URL?, category: ProcessCategory) -> NSImage {
        let key = bundleURL?.path ?? "__cat_\(category.rawValue)"
        lock.lock()
        if let existing = cache[key] {
            lock.unlock()
            return existing
        }
        lock.unlock()

        let image: NSImage
        if let bundleURL = bundleURL {
            image = NSWorkspace.shared.icon(forFile: bundleURL.path)
        } else {
            let symbolName: String
            switch category {
            case .apps: symbolName = "app.fill"
            case .background: symbolName = "gearshape.2.fill"
            case .system: symbolName = "cpu.fill"
            }
            image = NSImage(systemSymbolName: symbolName, accessibilityDescription: category.rawValue)
                ?? NSImage(size: NSSize(width: 24, height: 24))
        }
        image.size = NSSize(width: 28, height: 28)

        lock.lock()
        cache[key] = image
        lock.unlock()
        return image
    }
}
