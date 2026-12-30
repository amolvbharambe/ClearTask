import Foundation

enum AppInfo {
    static let appName = "ClearTask"
    static let productDescriptor = "Understand your Mac. Find what's slowing it down. Take control safely."
    static let bundleIdentifier = "com.amolvbharambe.cleartask"
    static let version = "2.7.0"
    static let buildNumber = 17
    static let repositoryURL: String? = "https://github.com/amolvbharambe/ClearTask"
    static let versionDisplay = "v\(version) (Build \(buildNumber))"
    static let releaseTrack = "Public Open-Source"
    static let authorName = "amolvbharambe"
    static let copyrightLine = "© 2026 \(authorName)"
    static let releaseDate = "2026-12-30"
    static let minimumMacOS = "macOS 13.0 (Ventura) or newer"

    static var architectureName: String {
        #if arch(arm64)
        return "Apple Silicon (arm64)"
        #elseif arch(x86_64)
        return "Intel (x86_64)"
        #else
        return "Unknown"
        #endif
    }

    static var shortArchTag: String {
        #if arch(arm64)
        return "AppleSilicon"
        #elseif arch(x86_64)
        return "Intel"
        #else
        return "macOS"
        #endif
    }

    static var macOSVersionString: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }

    struct ChangelogRelease: Identifiable {
        let id = UUID()
        let version: String
        let build: Int
        let date: String
        let headline: String
        let changes: [String]
    }

    static let keyboardShortcuts: [(shortcut: String, action: String)] = [
        ("Cmd + 1", "Open Overview dashboard"),
        ("Cmd + 2", "Open Apps & Tasks"),
        ("Cmd + 3", "Open Explain My Mac"),
        ("Cmd + 4", "Open Live Charts"),
        ("Cmd + 5", "Open Diagnostics & Reports"),
        ("Cmd + 6", "Open End-User Guide"),
        ("Cmd + ,", "Open Settings"),
        ("Shift + Cmd + ?", "Open End-User Guide from Help menu"),
        ("Cmd + R", "Refresh readings immediately"),
        ("Cmd + P", "Pause / Resume live monitoring")
    ]

    static let recentChanges: [String] = [
        "Release 2.7.0 (Live Power Watts, Separate Disk & Networks, Multi-Disk & Multi-Network): Added real measured live wattage (System Load W, Adapter Input/Rating W, Battery Flow ±W, Voltage V, Current mA) from AppleSmartBattery & PowerTelemetryData — zero sudo, TimeRemaining=65535 guarded.",
        "Split the combined Disk & Internet Overview card into two independent customizable cards: Disk & Drives and Internet & Networks (existing saved 'diskNet' layouts migrate automatically).",
        "Added Multi-Disk display (internal SSD(s) + external/USB/SD/mounted DMGs, deduplicating APFS system mounts) inside Overview, Live Charts, and Diagnostics → Storage.",
        "Added Multi-Network per-interface breakdown (Wi-Fi, Ethernet, Hotspot, plus separate VPN utun* tunnels excluded from physical totals to prevent double-counting) inside Overview and Live Charts, plus a Live Power (W) chart.",
        "Expanded zero-dependency regression tests from 124 to 137 assertions."
    ]

    static let versionHistory: [ChangelogRelease] = [
        ChangelogRelease(
            version: "2.7.0",
            build: 17,
            date: "2026-12-30",
            headline: "Live Power (W), Separate Disk & Network Cards, Multi-Disk & Multi-Network",
            changes: recentChanges
        ),
        ChangelogRelease(
            version: "2.6.1",
            build: 16,
            date: "2026-12-30",
            headline: "Menu Bar Auto-Slow Badge, Storage Cap Clarity, Export Safety & Doc Sync",
            changes: [
                "Added Menu Bar Auto-Slow (5s) badge, split Storage folder-vs-SHA-256 cap labels, safe palette filename sanitization, red error feedback, and synced Privacy/Help/CI docs (124/124 tests)."
            ]
        ),
        ChangelogRelease(
            version: "2.6.0",
            build: 15,
            date: "2026-12-27",
            headline: "Auto-Slow Battery Saver, Menu Bar Only / Login Item & Saved Palette Presets",
            changes: [
                "Added Auto-Slow toggle in Settings (5s when hidden/minimized or battery < 20%, unless High-Usage Alerts ON).",
                "Added Menu Bar Only launch mode and opt-in Start at Login via macOS 13+ SMAppService (OFF by default).",
                "Added Saved Custom Color Presets (up to 10 local palettes + Export/Import .json).",
                "Expanded regression tests to 116 assertions."
            ]
        ),
        ChangelogRelease(
            version: "2.5.2",
            build: 14,
            date: "2026-12-27",
            headline: "Low-CPU & Lower-RAM Overview & Charts in Default Eco Mode",
            changes: [
                "Default Eco mode skipped heavy progress-bar animations and chart polygon fills + lighter 2-row card grid, cutting Overview CPU to ~3.7–6.0% out of the box (110/110 tests)."
            ]
        ),
        ChangelogRelease(
            version: "2.5.1",
            build: 13,
            date: "2026-12-27",
            headline: "Event-Driven Running-Apps Cache (Major Main-Thread CPU Drop)",
            changes: [
                "Replaced per-tick NSWorkspace.shared.runningApplications IPC polling with launch/terminate notification caching in Eco mode (~4× CPU drop on About tab, 110/110 tests)."
            ]
        ),
        ChangelogRelease(
            version: "2.5.0",
            build: 12,
            date: "2026-12-27",
            headline: "Low-CPU SwiftUI Isolation, Full Custom Palette, App Menus & End-User Guide",
            changes: [
                "Isolated ClearTaskApp/MainRootView/AboutView/SettingsView from 2s ticks, added Eco vs. Classic Monitoring Mode toggle, 10 themes + 8 accent swatches + full Custom Palette editor, native Settings (Cmd+,) & Help menu, and version-matched End-User Guide (110/110 tests)."
            ]
        ),
        ChangelogRelease(
            version: "2.4.1",
            build: 11,
            date: "2026-12-27",
            headline: "Low-CPU & Steady-Memory Performance Hotfix",
            changes: [
                "Wrapped background scans in autoreleasepool, added per-PID static metadata cache, throttled disk/battery polling to 10s, lazy Menu Bar popover mounting, and pause-aware header timer (104/104 tests)."
            ]
        ),
        ChangelogRelease(
            version: "2.4.0",
            build: 10,
            date: "2026-12-27",
            headline: "Read-Only Storage Drill-Down, Old Downloads & Duplicate Candidates",
            changes: [
                "Added StorageInsights.swift with Largest Files (top 15 >= 1 MB), Old Downloads (30–89d and 90+ days), Duplicate File Candidates (size pre-filter + streaming SHA-256), scan completeness badge, and last scan timestamp (104/104 tests)."
            ]
        ),
        ChangelogRelease(
            version: "2.3.0",
            build: 9,
            date: "2026-12-27",
            headline: "Correlation-Aware Root Causes & Richer App Profiles",
            changes: [
                "Multi-signal Root Cause correlation (CPU/Disk/Memory/Thermal), evidence timestamps, Disk/Wakeup/Runtime app profiles, calm green-pressure notices, CI pinned to macos-15 (99/99 tests)."
            ]
        ),
        ChangelogRelease(
            version: "2.2.0",
            build: 8,
            date: "2026-12-27",
            headline: "Stability, Termination Safety, Data Confidence & Release Manifest",
            changes: [
                "Live PID + start-time + name revalidation before Quit/Force Quit, local Action Safety Log, Health Score Data Confidence, release manifest JSON, and QA/privacy docs (91/91 tests)."
            ]
        ),
        ChangelogRelease(
            version: "2.1.0",
            build: 7,
            date: "2026-12-27",
            headline: "Insights, External Drives, Network State, 7-Day Trends & Safe Restart",
            changes: [
                "Completed all 11 roadmap upgrades: Worst Moments, Sleep Drain Tracker, Process Lookup, External Drives, NWPathMonitor Network State, JSON Report Compare, opt-in 7-day persistence, Safe Restart Checklist, GitHub Actions CI, SHA-256 checksums, and Screenshots Guide (79/79 tests)."
            ]
        ),
        ChangelogRelease(
            version: "2.0.0",
            build: 5,
            date: "2026-12-27",
            headline: "Premium Experience — Customizable Dashboard, Menu Bar & Accessibility",
            changes: [
                "Customizable Overview dashboard (reorder/hide cards + section toggles), Larger Text readability mode, upgraded Menu Bar Quick Verdict Panel, live Cmd+1..5 / Cmd+R / Cmd+P shortcuts, and 67/67 passing tests."
            ]
        ),
        ChangelogRelease(
            version: "1.3.0",
            build: 4,
            date: "2026-12-27",
            headline: "Diagnostics, Battery/Storage Intelligence & Privacy Center",
            changes: [
                "Added 6-Step Guided Mac Performance Check, HTML/TXT/JSON Report Export with privacy redaction preview.",
                "Added Battery Intelligence (measured AppleSmartBattery vs. estimated app energy) and read-only Storage Intelligence.",
                "Added Privacy & Trust Center, expanded 20+ startup helper explanations, and 60/60 passing tests."
            ]
        ),
        ChangelogRelease(
            version: "1.2.0",
            build: 3,
            date: "2026-12-27",
            headline: "Intelligence — \"Explain My Mac\"",
            changes: [
                "Transparent 0–100 Mac Health Score with 5 weighted sub-scores and delta explanations.",
                "Multi-range 2 min / 15 min / 1 hr / 24 hr timeline buffer, What's Changed baseline comparison, per-app behavior profiles, Root Cause Confidence/Evidence, and 90s Before-and-After Verification.",
                "Unified Everyday / Technical mode switch and 52/52 passing regression tests."
            ]
        ),
        ChangelogRelease(
            version: "1.1.0",
            build: 2,
            date: "2026-12-27",
            headline: "Reliability, Accuracy & Measurement Safeguards",
            changes: [
                "Added PID reuse detection using kernel start time (pbi_start_tvsec/usec).",
                "Switched network tracking to per-interface counters (en0, en1, etc.).",
                "Added Data Quality pill (Calibrating / Live / Delayed / Stale / Paused), Estimate labels, ClearTask self-overhead readout, and VoiceOver polish.",
                "Added zero-dependency regression test suite (35/35 passed) and Master Enhancement Spec doc."
            ]
        ),
        ChangelogRelease(
            version: "1.0.0",
            build: 1,
            date: "2026-12-27",
            headline: "Initial Release (Personal Build)",
            changes: [
                "Initial release of ClearTask with plain-English health summary (Calm / Busy / Heavy).",
                "Smart App Grouping merges helper processes under one readable app row, with optional expand for individual PIDs.",
                "\"Why Is My Mac Slow?\" Advisor, Live 60-sample charts, Safe Controls (Gentle Quit / red Force Quit / Protected Guard).",
                "Read-only Startup & Login Items viewer, Menu Bar mini-monitor, High-Usage Alerts with Quiet Hours & Daily Reminder.",
                "Themes (System, Light, Dark, AMOLED True Black #000000), Performance controls, and plain-English ? help on every item."
            ]
        )
    ]

    struct TipItem: Identifiable {
        let id = UUID()
        let icon: String
        let title: String
        let summary: String
        let details: String
        let example: String
        let helpKey: String
    }

    static let tips: [TipItem] = [
        TipItem(
            icon: "hand.raised.fill",
            title: "Always try Quit (Gentle) before Force Quit",
            summary: "Gentle Quit asks an app politely to close so it can save your open files and finish background writes.",
            details: "Force Quit stops the app instantly with zero warning, like unplugging a lamp. Only use Force Quit when an app is completely frozen (spinning beachball) for more than a minute.",
            example: "If Microsoft Word freezes, wait 30–60 seconds first. Use Quit Gently; if nothing happens, use Force Quit.",
            helpKey: "tip.quit_vs_force"
        ),
        TipItem(
            icon: "memorychip",
            title: "High Active Memory is NOT always bad",
            summary: "macOS intentionally keeps recently closed files and apps in memory so reopening them feels instant.",
            details: "What actually slows a Mac down is high Memory Pressure (Yellow or Red) and heavy Swap usage — meaning your Mac has run out of quick memory and is borrowing slower SSD storage.",
            example: "Using 12 GB out of 16 GB with Green Memory Pressure is completely healthy and fast.",
            helpKey: "tip.memory_myth"
        ),
        TipItem(
            icon: "shield.lefthalf.filled",
            title: "What kernel_task actually does",
            summary: "When kernel_task uses lots of CPU, your Mac is usually cooling itself down — not broken.",
            details: "macOS uses kernel_task to keep the processor slightly busy with empty cooling cycles when the laptop gets warm. Never try to quit kernel_task (and macOS will not let you anyway).",
            example: "If kernel_task spikes during a video call, lift the Mac off a soft bed/pillow and check your vents.",
            helpKey: "tip.kernel_task"
        ),
        TipItem(
            icon: "globe",
            title: "Why browsers use so much memory",
            summary: "Each browser tab runs like a mini app to keep one crashed website from closing all your tabs.",
            details: "ClearTask groups all helper tabs under your browser name so the list stays tidy. Expand the arrow next to Chrome, Safari, or Arc to see how much memory helpers use together.",
            example: "Closing 15 idle shopping or video tabs can free 2–5 GB of Active Memory instantly.",
            helpKey: "tip.browser_tabs"
        ),
        TipItem(
            icon: "gauge.medium",
            title: "Understanding Calm, Busy, and Heavy",
            summary: "ClearTask translates confusing percentages into three everyday traffic-light states.",
            details: "Calm (Green) means plenty of breathing room. Busy (Amber) means normal heavy work like a video call or photo export. Heavy (Red) means your Mac may feel slow or warm right now.",
            example: "A Mac showing Busy during a Zoom call with screen sharing is completely normal.",
            helpKey: "tip.health_levels"
        ),
        TipItem(
            icon: "battery.100.bolt",
            title: "Power Drain adds up quickly on battery",
            summary: "Background apps that wake the processor hundreds of times per second drain battery even when hidden.",
            details: "Open the Advisor tab when unplugged to spot apps with high Power Drain, then gently quit apps you are not actively using.",
            example: "Quitting an unused cloud sync app or idle video editor on a flight can add 1–2 hours of battery life.",
            helpKey: "tip.power_drain"
        ),
        TipItem(
            icon: "arrow.clockwise",
            title: "A simple restart clears tired background helpers",
            summary: "If your Mac has been awake for weeks without restarting, tiny memory leftovers pile up.",
            details: "Check your Uptime on the Overview page. Restarting once every 1–2 weeks clears temporary caches and resets stuck services cleanly.",
            example: "Click Apple menu → Restart after saving your open work.",
            helpKey: "tip.restart"
        ),
        TipItem(
            icon: "internaldrive",
            title: "Keep at least 15–20 GB of free storage",
            summary: "macOS needs free disk space for temporary Swap memory and smooth updates.",
            details: "When your drive is nearly full, apps launch slower and Memory Pressure climbs sooner because macOS has nowhere to park overflow data.",
            example: "Check the Storage Free card on Overview; yellow/red means it is time to clear old downloads or videos.",
            helpKey: "tip.disk_space"
        ),
        TipItem(
            icon: "cpu",
            title: "Apple Silicon vs Intel behavior",
            summary: "Apple Silicon Macs handle memory compression faster and run cooler than most Intel Macs.",
            details: "macOS restricts standard non-admin apps from reading exact per-app GPU percentages on Apple Silicon and root-owned process memory internals. ClearTask reports only real data your Mac allows.",
            example: "This copy of ClearTask was compiled natively for \(architectureName).",
            helpKey: "tip.arch_notes"
        )
    ]
}
