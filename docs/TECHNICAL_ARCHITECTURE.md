# Technical Architecture (`v2.2.0 Build 8`)

ClearTask is a **100% offline, zero-dependency native macOS application** written in **Swift 5**, **SwiftUI**, and **AppKit**, compiled directly with Apple's built-in `swiftc` compiler (no Xcode project required).

## Module Boundaries (`Sources/`)
### 1. Pure `Foundation`-Only Core (Tested Directly via `Tests/run_tests.sh`)
- `TelemetryMath.swift` — PID-reuse delta guard (`pbi_start_tvsec` + `pbi_start_tvusec`), per-interface network delta & wrap protection, data freshness states, memory pressure fallback, Quiet Hours window math.
- `IntelligenceEngine.swift` — Multi-range rolling ring buffer (`2m / 15m / 1h / 24h`), weighted `0–100` Health Score with missing-data renormalization & explicit `dataConfidence`, baseline comparison, per-app behavior profiles, 90-second post-quit verification.
- `DiagnosticsEngine.swift` — 6-step diagnostic workflow, privacy redaction, HTML XSS escaping, TXT/JSON/HTML report rendering.
- `DashboardConfig.swift` — Customizable Overview layout (`Codable`, bounds-safe reorder, invariant ≥1 visible card, corrupt-data recovery).
- `InsightsEngine.swift` — Session worst-moment coalescing (60s window, top 5), sleep drain evaluator, JSON report parser & diff engine.
- `TrendPersistence.swift` — Opt-in local 7-day trend store (`~/Library/Application Support/ClearTask/trends_7d.json`, `0600`, max `1008` entries, auto-pruned).
- `ProcessSafety.swift` — Live TOCTOU revalidation before `terminate()`/`kill()` and bounded 50-entry RAM `ActionAuditEntry` log.

### 2. Native macOS Telemetry & Services
- `SystemMonitor.swift` — Serial `.utility` queue using Mach `host_statistics64`, `libproc` (`proc_listallpids`, `proc_pidinfo`, `proc_pidpath`, `proc_pid_rusage`), `sysctlbyname`, `getifaddrs`, `mach_timebase_info`, monotonic `systemUptime`, `NSWorkspace` sleep/wake observers, and live PID revalidation on termination.
- `BatteryReader.swift` — `IOKit.ps` + `AppleSmartBattery` (`kIOMainPortDefault`, `IOObjectRelease` via `defer`).
- `StorageAnalyzer.swift` — On-demand, read-only home folder scan (25,000-file cap/folder).
- `StartupScanner.swift` — Read-only `LaunchAgents` / `LaunchDaemons` `.plist` reader.
- `ExternalDriveMonitor.swift` — Read-only `mountedVolumeURLs` checker.
- `NetworkStateMonitor.swift` — Local `NWPathMonitor` (`Wi-Fi / Ethernet / Hotspot / Offline / Low Data Mode`).
- `AlertManager.swift` — Safe `UNUserNotificationCenter` wrapper with 2-tick debounce, cooldown, Quiet Hours, and daily calendar trigger.
- `AppInfo.swift`, `Models.swift`, `HelpCatalog.swift`, `ProcessCatalog.swift`.

### 3. UI & App Shell
- `ThemeAndComponents.swift`, `MainViews.swift`, `SecondaryViews.swift`, `DiagnosticsAndPrivacyViews.swift`, `InfoAndSettingsViews.swift`, `MenuBarController.swift`, `ClearTaskApp.swift`.

## Build & Distribution Pipeline
- `build.sh` reads version/build from `Sources/AppInfo.swift`, generates `AppIcon.icns` via AppKit + `iconutil`, compiles separate `arm64-apple-macos13.0` and `x86_64-apple-macos13.0` slices, ad-hoc signs, verifies with `lipo -archs`, packages `.dmg`s, writes `SHA256SUMS_v*.txt`, and generates `release_manifest_v*.json`.
- `.github/workflows/build.yml` runs tests, builds both archs, and uploads `.dmg` + checksum + manifest artifacts on `main` pushes and PRs.

## Recovery & Settings Behavior
- Preferences live in standard local `UserDefaults` (`ct.*` keys); Reset to Defaults restores clean values without touching macOS or user files.
- Corrupt `DashboardLayout` or `trends_7d.json` data recovers cleanly to safe defaults instead of crashing.
