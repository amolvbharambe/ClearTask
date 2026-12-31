# Technical Architecture (`v2.11.3 Build 26`)

ClearTask is a **100% offline, zero-dependency native macOS application** written in **Swift 5**, **SwiftUI**, and **AppKit**, compiled directly with Apple's built-in `swiftc` compiler (no Xcode project required).

## Module Boundaries (`Sources/`)
### 1. Pure `Foundation`-Only Core (Tested Directly via `Tests/run_tests.sh` — 180 Assertions)
- `TelemetryMath.swift` — PID-reuse delta guard (`pbi_start_tvsec` + `pbi_start_tvusec`), per-interface network deltas (`computeNetworkInterfaceDeltas` separating physical vs. VPN `utun*` so totals never double-count) & wrap protection, `LivePowerSourceMode` (`.liveSystem` / `.liveChip` / `.standard`), `SMCPowerReading`, `decodeSMCFloatWatts` (little-endian IEEE 754 `flt `), `ChipPowerReading`, `classifyIOReportEnergyChannel`, `energyDeltaToWatts`, `buildChipPowerReading`, `LivePowerReading` / `computeLivePower` (`PowerTelemetryData` `mW → W`, signed `Int64` amperage, `TimeRemaining == 65535` sentinel guard, `UpdateTime` freshness helpers `powerAgeShort` / `powerFreshnessLabel`), `pickVolumeFreeBytes` (non-APFS free-space fallback), data freshness states, memory pressure fallback, Quiet Hours window math, and `effectiveRefreshInterval` Auto-Slow calculation.
- `IntelligenceEngine.swift` — Multi-range rolling ring buffer (`2m / 15m / 1h / 24h`), weighted `0–100` Health Score with missing-data renormalization & explicit `dataConfidence`, baseline comparison, multi-signal root-cause correlation, per-app behavior profiles, and 90-second post-quit verification.
- `DiagnosticsEngine.swift` — 6-step diagnostic workflow, privacy redaction, HTML XSS escaping, and TXT/JSON/HTML report rendering.
- `DashboardConfig.swift` — Customizable 5-card Overview layout (`processor`, `memory`, `disk`, `network`, `energy`; `Codable`, custom `init(from:)` migrating legacy `"diskNet"` → `[.disk, .network]`, bounds-safe reorder, invariant ≥1 visible card, corrupt-data recovery).
- `InsightsEngine.swift` — Session worst-moment coalescing (60s window, top 5), sleep drain evaluator, and JSON report parser & diff engine.
- `TrendPersistence.swift` — Opt-in local 7-day trend store (`~/Library/Application Support/ClearTask/trends_7d.json`, `0600`, max `1008` entries, auto-pruned).
- `ProcessSafety.swift` — Live TOCTOU revalidation before `terminate()`/`kill()` and bounded 50-entry RAM `ActionAuditEntry` log.
- `StorageInsights.swift` — Largest-files ranking, old-Downloads buckets (`30–89d` / `90+d`), size pre-filter + duplicate grouping, and split folder-vs-`SHA-256`-cap completeness labels.
- `ThemeMath.swift` — `#RRGGBB` hex parsing/formatting, WCAG 2.1 contrast ratio math, `CustomPaletteConfig`, `SavedPalettePreset` upsert/export/import helpers, and `safeFilenameComponent` sanitization.

### 2. Native macOS Telemetry & Services
- `SystemMonitor.swift` — Serial `.utility` queue wrapped in `autoreleasepool`, Mach `host_statistics64`, `libproc` (`proc_listallpids`, `proc_pidinfo`, `proc_pidpath`, `proc_pid_rusage`), `sysctlbyname`, `getifaddrs`, `mach_timebase_info`, monotonic `systemUptime`, `NSWorkspace` sleep/wake observers, per-PID `staticMetaCache`, event-driven `runningAppCache` (`didLaunch`/`didTerminate` in Eco mode), 10s slow-sensor throttling, Auto-Slow (`5s` when hidden/minimized or battery `< 20%`, overridden when Alerts ON), and live PID revalidation on termination.
- `BatteryReader.swift` — `IOKit.ps` + `AppleSmartBattery` (`kIOMainPortDefault`, `IOObjectRelease` via `defer`), plus `readLivePower()` for `PowerTelemetryData` (`SystemLoad`, `SystemPowerIn`, `BatteryPower`), `AdapterDetails.Watts`, `Voltage`, and signed `InstantAmperage`/`Amperage`.
- `SMCPowerReader.swift` — Zero-`sudo`, zero-entitlement `AppleSMC` reader (`PSTR` whole-Mac watts + `PDTR` DC-in watts, exact 80-byte `SMCKeyData` ABI with `data8` at offset `42` and `bytes` at offset `48`), key-info caching (immediately caches missing, non-4-byte, or non-`"flt "` keys to avoid re-polling), and `IOServiceClose`/`IOObjectRelease` cleanup in `deinit` (`#if !arch(arm64)` safe fallback).
- `IOReportPowerReader.swift` — Optional Apple Silicon live chip power reader (`dlopen`/`dlsym` on `/usr/lib/libIOReport.dylib` `"Energy Model"`, zero hard link, zero `sudo`), reporting top-level `CPU / GPU / ANE` (+ optional `DRAM`) watts on every 1–2s tick with automatic fallback to `AppleSMC PSTR` / `AppleSmartBattery` when unavailable or zero-restricted on M4+.
- `StorageAnalyzer.swift` — On-demand, read-only home folder scan (`25,000`-file cap/folder) + streaming 64 KB `CryptoKit` `SHA-256` duplicate candidates (`1–250 MB`, `60`-file cap) with separate `wasFolderCapped` / `wasDuplicateHashCapped` reporting.
- `StartupScanner.swift` — Read-only `LaunchAgents` / `LaunchDaemons` `.plist` reader.
- `ExternalDriveMonitor.swift` — Read-only `mountedVolumeURLs` checker listing all mounted volumes (`scanAllMountedVolumes()`, internal + external/removable/DMGs, skipping `/System/Volumes/*` duplicates).
- `NetworkStateMonitor.swift` — Local `NWPathMonitor` (`Wi-Fi / Ethernet / Hotspot / Offline / Low Data Mode` + `availableInterfaces` type map).
- `LoginItemHelper.swift` — Opt-in macOS 13+ `SMAppService.mainApp` Start at Login wrapper (strictly OFF by default, zero admin rights, zero LaunchAgent plist writes).
- `AlertManager.swift` — Safe `UNUserNotificationCenter` wrapper with 2-tick debounce, cooldown, Quiet Hours, and daily calendar trigger.
- `AppInfo.swift`, `Models.swift`, `HelpCatalog.swift`, `ProcessCatalog.swift`.

### 3. UI & App Shell (Low-CPU SwiftUI Isolation)
- `AppRuntime` (non-`ObservableObject`) + `MonitorStatusState` leaf views isolate `WindowGroup`, `MainRootView`, `About`, `Settings`, `Tips`, `Changes`, and `User Guide` from 2-second monitor ticks.
- **Eco Smart-Throttled** (default) skips animated progress bars, filled chart polygons, and per-tick LaunchServices polling while **Classic Direct Polling** keeps full animations and direct reads; `OverviewView` uses a lightweight 2-row `HStack`/`VStack` card grid.
- Views & shell: `ThemeAndComponents.swift`, `MainViews.swift`, `SecondaryViews.swift`, `DiagnosticsAndPrivacyViews.swift`, `InfoAndSettingsViews.swift`, `UserGuideView.swift` (version-matched End-User Guide + Markdown export), `MenuBarController.swift` (lazy `NSPopover` mounting + `lastButtonKey` cache + `Auto-Slow (5s)` popover badge), and `ClearTaskApp.swift` (native `Settings…` `Cmd+,`, `Navigate` `Cmd+1..6`, and `Help` menu).

## Build & Distribution Pipeline
- `build.sh` reads version/build from `Sources/AppInfo.swift`, generates `AppIcon.icns` via AppKit + `iconutil`, compiles separate `arm64-apple-macos13.0` and `x86_64-apple-macos13.0` slices (linking `AppKit`, `SwiftUI`, `Combine`, `IOKit`, `Network`, `ServiceManagement`, and `UserNotifications`), ad-hoc signs, verifies with `lipo -archs`, packages `.dmg`s via `diskutil image create from --format UDZO --volumeName` (only when supported; falls back cleanly to `hdiutil create -volname` on macOS 13–15), writes `SHA256SUMS_v*.txt`, and generates `release_manifest_v*.json`.
- `.github/workflows/build.yml` runs `Tests/run_tests.sh`, builds both architectures on `macos-15` by default (with a manual `workflow_dispatch` runner picker for `macos-14`, `macos-latest`, or `macos-15-intel`, `timeout-minutes: 15`), and uploads `.dmg`, checksum, and manifest artifacts on `main` pushes and PRs.

## Recovery & Settings Behavior
- Preferences, custom palette overrides (`ct.customPalette`), and up to 10 saved presets (`ct.savedPalettes`) live in standard local `UserDefaults` (`ct.*` keys). Reset to Defaults preserves saved custom palette presets and `SMAppService` registration without touching macOS or user files.
- Corrupt `DashboardLayout`, `CustomPaletteConfig`, `savedPalettes`, or `trends_7d.json` data recovers cleanly to safe defaults instead of crashing.
