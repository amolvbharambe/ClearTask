# Changelog

## `v2.7.0 (Build 17)` — 2026-12-30
- **Live Power Consumption (`W`) (`BatteryReader.swift`, `TelemetryMath.swift`, `MainViews.swift`, `SecondaryViews.swift`, `DiagnosticsAndPrivacyViews.swift`):** Reads real measured hardware watts from `AppleSmartBattery` & `PowerTelemetryData` (`SystemLoad`, `SystemPowerIn`, `BatteryPower`, `AdapterDetails.Watts`, `Voltage × signed Int64 Amperage`, guarding `TimeRemaining == 65535`) — zero `sudo`. Adds live `W` card on Overview, optional Live Power (`W`) chart, and Live Power tiles in **Diagnostics → Battery** while keeping per-app Power Drain honestly labeled `(Estimate)`.
- **Separate `Disk & Drives` and `Internet & Networks` Cards (`DashboardConfig.swift`, `MainViews.swift`):** Splits `diskNet` into 2 independent customizable cards (`5` total) with backwards-compatible decoding so legacy `"diskNet"` JSON layouts migrate cleanly to `[.disk, .network]`.
- **Multi-Disk Support (`ExternalDriveMonitor.swift`, `SystemMonitor.swift`, `MainViews.swift`, `SecondaryViews.swift`, `DiagnosticsAndPrivacyViews.swift`):** Lists internal SSD(s) plus external/USB/SD/mounted DMGs (skipping duplicate `/System/Volumes/*` APFS firmlink mounts) inside Overview, Live Charts, and Diagnostics → Storage.
- **Multi-Network Support (`TelemetryMath.swift`, `NetworkStateMonitor.swift`, `SystemMonitor.swift`, `MainViews.swift`, `SecondaryViews.swift`):** Computes per-interface Download/Upload speeds separately (`en0`, `en7`, `pdp_ip*`, etc.) and maps `NWPathMonitor.availableInterfaces` labels. Lists VPN tunnels (`utun*`) separately and excludes them from physical totals to prevent double-counting.
- Regression tests expanded from **124** to **137 assertions** (`v2.7.0` power math, legacy `diskNet` migration, multi-network VPN separation).

## `v2.6.1 (Build 16)` — 2026-12-30
- **Menu Bar `Auto-Slow (5s)` Indicator (`MenuBarController.swift`):** Observes `MonitorStatusState` so the Menu Bar popover shows a live green `Auto-Slow (5s)` badge when polling drops to `5s` (window hidden/minimized or battery `< 20%`, unless Alerts are ON).
- **Split Storage Scan Completeness (`StorageInsights.swift`, `StorageAnalyzer.swift`, `DiagnosticsAndPrivacyViews.swift`):** Separates the `25,000`-file folder cap from the `60`-file duplicate `SHA-256` hash cap and shows which cap hit inside the Storage banner.
- **Palette Export Safety & Error Coloring (`ThemeMath.swift`, `InfoAndSettingsViews.swift`):** Adds `ThemeMath.safeFilenameComponent(_:)` to strip `/`, `\`, `:`, and invalid filename characters on `.json` export; colors palette and Login Item errors red instead of green; clarifies in the Reset alert that saved presets and `Start at Login` registration are preserved.
- **Privacy, Help & Public Wording Alignment (`DiagnosticsAndPrivacyViews.swift`, `HelpCatalog.swift`, `InfoAndSettingsViews.swift`, `UserGuideView.swift`):** Updates `Privacy & Trust Center` (`SHA-256`, `SMAppService`, `ct.customPalette`/`ct.savedPalettes`, `lsof ... || echo "0 open network sockets"`), `Help` popovers (`2m / 15m / 1h / 24h`, `5` Diagnostics tabs, dynamic track wording), and `/Applications` upgrade note.
- **Docs & CI Sync:** Refreshes `docs/TECHNICAL_ARCHITECTURE.md`, `docs/PRIVACY_VERIFICATION.md`, `docs/SCREENSHOTS_GUIDE.md`, `README.md`, `CONTRIBUTING.md`, `RELEASE_CHECKLIST.md`, and removes the stale hardcoded `(99 tests)` label in `.github/workflows/build.yml`.
- Regression tests expanded from **116** to **124 tests**.

## `v2.6.0 (Build 15)` — 2026-12-27
- **Auto-Slow Battery Saver (`TelemetryMath.swift`, `SystemMonitor.swift`):** Slows refresh automatically to `5s` when the main window is hidden/minimized/closed or battery `< 20%`, unless High-Usage Alerts are enabled; toggleable in **Settings → Performance Controls** with a live `Active (5s)` badge.
- **Menu Bar Only Launch & Opt-In `"Start at Login"` (`LoginItemHelper.swift`):** Adds guarded **Start in Menu Bar Only** launch mode (dock reopen restores the window) and opt-in macOS 13+ **`SMAppService.mainApp`** toggle (strictly OFF by default, shows honest `Requires Approval` link).
- **Saved Custom Color Presets (`.json`) (`ThemeMath.swift`, `InfoAndSettingsViews.swift`):** Save/apply/delete up to 10 named local palettes plus **Export `.json`** / **Import Palette (`.json`)** (preserved across Reset to Defaults).
- Regression tests expanded to **116 tests** (all 110 existing tests preserved).

## `v2.5.2 (Build 14)` — 2026-12-27
- **Default Eco Low-CPU Overview & Charts (`MainViews.swift`, `SecondaryViews.swift`, `ThemeAndComponents.swift`):**
  - Default **Eco Smart-Throttled** mode now disables `MetricCard` progress-bar `.animation` and `LiveLineChart` filled polygons across both **Overview** and **Live Charts** (proven ~`4.5×` CPU drop `21.4% → 3.7–5.2%` and `-129 MB` RAM `236M → 107M` during live `top` testing).
  - Replaced Overview's 4-card `LazyVGrid` with a lightweight 2-row `HStack`/`VStack` grid.
  - Tuned `AppIconThumbnail` interpolation from `.high` to `.medium` for cheaper small-icon draws.
  - **Classic Direct Polling** mode keeps full smooth animations and filled chart polygons.
- Preserves all **110** regression tests and every `v2.5.1` feature.

## `v2.5.1 (Build 13)` — 2026-12-27
- **Main-Thread LaunchServices CPU Fix (`SystemMonitor.swift`):** Replaced per-tick `NSWorkspace.shared.runningApplications` IPC queries (found at ~`162 ms / 3s` in `sample` profiling) with an event-driven `runningAppCache` updated via `didLaunchApplicationNotification` / `didTerminateApplicationNotification` in **Eco** mode.
- **Classic Direct Polling** preserves every-tick scanning, and manual **Refresh (`Cmd + R`)** always rebuilds the cache immediately.
- Preserves all **110** regression tests and every `v2.5.0` feature.

## `v2.5.0 (Build 12)` — 2026-12-27
- **Low-CPU SwiftUI Redraw Isolation:** Moved `SystemMonitor`, `AlertManager`, `NetworkStateMonitor`, and `MenuBarController` into a non-`ObservableObject` `AppRuntime` container and added tiny `MonitorStatusState` leaf views so `WindowGroup`, `MainRootView`, `About`, `Settings`, `Tips`, `Changes`, and `User Guide` stop re-laying out on every 2-second scan.
- **Monitoring Mode Toggle (Eco vs. Classic):** Lets users choose between **Eco Smart-Throttled** (default: 10s disk/battery cache, 10s self-overhead readout, pause-aware header clock) and **Classic Direct Polling** inside **Settings → Performance Controls**.
- **10 Themes, 8 Accent Swatches & Full Custom Color Palette (`ThemeMath.swift`):** Preserves `System`, `Light`, `Dark`, and **AMOLED True Black (`#000000`)**; adds `Ocean Midnight`, `Forest Slate`, `Nord Frost`, `Warm Paper`, `Plum Dusk`, and `High Contrast`; adds 8 quick-select accents + custom picker; adds a full custom palette editor (Window, Sidebar, Card, Subtle Well, Borders, Primary Text, Secondary Text, Accent) with live WCAG contrast warning and **Reset Custom Colors**.
- **Native macOS App Menu Bar:** Adds **`ClearTask → Settings…` (`Cmd + ,`)**, **`Navigate → End-User Guide` (`Cmd + 6`)**, and a full **`Help`** menu (`End-User Guide` on `Shift + Cmd + ?`, `Tips & Tricks`, `Recent Changes`, `Version History`, `Privacy & Trust Center`, `About`).
- **In-App Version-Matched End-User Guide (`UserGuideView.swift`):** Dynamically stamped with live Version, Build, Architecture, Track, What's New, install/upgrade/uninstall steps, feature walkthrough, shortcuts, FAQ, and Copy/Save Markdown.
- Regression tests expanded to **110 tests** (all 104 existing tests preserved).

## `v2.4.1 (Build 11)` — 2026-12-27
- **Low-CPU & Steady-Memory Performance Hotfix:**
  - Wrapped `SystemMonitor` background scan loop in `autoreleasepool` to drain temporary macOS objects immediately and eliminate large memory swings.
  - Added per-PID static metadata cache (`identity` + `rawName` + `isRegularGUI` + `bundleId`) so unchanged processes skip repeated `proc_pidpath`, `URL`, and catalog lookups.
  - Throttled automatic root disk-space and battery polling to every 10s (manual **Refresh** / `Cmd+R` still forces an immediate read).
  - Lazily mounts `MenuBarPopoverView` only while the popover is open (`popoverDidClose` releases it) and skips redundant menu bar button redraws / symbol allocations.
  - Paused the header status pill timer while monitoring is **Paused** and matched its cadence to `max(2.0, refreshInterval)`.
  - Preserves all **104** regression tests and existing features.

## `v2.4.0 (Build 10)` — 2026-12-27
- **Read-Only Storage Drill-Down (`StorageInsights.swift`, `StorageAnalyzer.swift`):** Adds **Largest Files Found** (top 15 ≥ 1 MB across Downloads, Desktop, Movies, Documents, App Logs, and Trash), **Old Downloads** (`30–89 days` and `90+ days` untouched), and **Duplicate File Candidates** (exact byte size pre-filter + streaming 64 KB `SHA-256` hash across `1 MB – 250 MB`, capped at 60 hashed files per scan to protect SSDs/battery).
- **Scan Completeness & Timestamps:** Displays Last Scan Timestamp, `Complete` / `Partial (safety cap reached)` badge, and total items inspected inside **Diagnostics → Storage**.
- **Strictly Read-Only Safety:** Zero files are ever deleted automatically; every item includes a **Show in Finder** button.
- Regression tests expanded to **104 tests** (all 99 existing tests preserved).

## `v2.3.0 (Build 9)` — 2026-12-27
- **Correlation-Aware Root Causes:** Correlates CPU, Disk I/O, Memory Pressure, and Thermal State per app with matched signal pills and evidence timestamps; requires sustained duration or multi-signal correlation for High confidence.
- **Richer App Behavior Profiles:** Tracks Avg/Peak Disk I/O, Avg Wake-ups/sec, and Runtime since launch.
- **Calm Baseline Notices:** When an app uses more RAM than its recent baseline while Memory Pressure remains Green, explains calmly that no immediate action is necessary.
- Regression tests expanded to **99 tests** (all 91 existing tests preserved).

## `v2.2.0 (Build 8)` — 2026-12-27
- **Termination Safety (`ProcessSafety.swift`):** Revalidates live `PID`, kernel start time (`pbi_start_tvsec`/`usec`), and process name immediately before `Quit Gently` / `Force Quit` to eliminate the PID-reuse race window while a confirmation dialog is open.
- **Action Safety Log:** Records Quit Gently, Force Quit, Blocked (Protected / PID Reused / Name Changed), and Denied (`EPERM`) outcomes inside Privacy & Trust Center (bounded 50-entry RAM log).
- **Health Score Data Confidence:** Explicit `High / Medium / Low` confidence badge, excludes missing storage totals (renormalizing weights instead of silently scoring `100`), flags restricted process counts, and softens healthy-uptime penalties.
- **Release Manifest & QA Docs:** `build.sh` generates `release_manifest_v2.2.0_Build8.json`; added `docs/PRIVACY_VERIFICATION.md`, `docs/RELEASE_CHECKLIST.md`, and `docs/TECHNICAL_ARCHITECTURE.md`; updated GitHub Actions CI to upload manifest.
- Regression tests expanded to **91 tests** (all 79 existing tests preserved).

## `v2.1.0 (Build 7)` — 2026-12-27
- Completed all 11 roadmap upgrades:
  - **Worst Moments This Session** recorder (60s deduplication, top 5 dips).
  - **Sleep / Overnight Battery Drain Tracker** (`NSWorkspace` sleep/wake events, zero `sudo`).
  - **"What Is This Process?"** offline lookup inside Tips & Tricks.
  - **External Drive & Mount Health Card** inside Diagnostics → Storage (read-only).
  - **Network State Card** (`NWPathMonitor`: Wi-Fi/Ethernet/Hotspot/Offline/Low Data Mode, zero packet reading).
  - **Compare Two Saved JSON Reports** (`Before vs. After` diff) inside Diagnostics → Compare.
  - **Opt-In Local 7-Day Trend Storage** (OFF by default, `0600` permissions, auto-pruned to 7 days, one-click delete).
  - **Safe Restart Checklist & "Is an App Frozen?" Rescue Guide** inside Explain My Mac.
  - **GitHub Actions CI** (`.github/workflows/build.yml`), automatic **`SHA256SUMS_v*.txt`** generation in `build.sh`, **`SECURITY.md` response SLA**, and **privacy-safe Screenshots Guide** (`docs/SCREENSHOTS_GUIDE.md`).
- Regression tests expanded to **79 tests**.

## `v2.0.0 (Build 5)` — 2026-12-27
- Customizable Overview dashboard (`DashboardConfig.swift`): reorder/hide metric cards (keeps at least 1 visible) and toggle Quick Info Strip, Live CPU Sparkline, and Top 5 Apps.
- Larger Text readability mode inside Settings.
- Upgraded Menu Bar Quick Verdict Panel (`0–100` score, top drag factor, `CPU / Memory / Thermal / Disk Free`, jump buttons).
- Live keyboard shortcuts (`Cmd+1..5`, `Cmd+R`, `Cmd+P`) and Shortcuts Legend card.
- Regression tests expanded to **67 tests**.

## `v1.3.0 (Build 4)` — 2026-12-27
- Diagnostics Hub: 6-Step Guided Mac Performance Check, HTML/TXT/JSON Report Export with live preview & privacy redaction, Battery Intelligence (`AppleSmartBattery`), and on-demand read-only Storage Intelligence.
- Privacy & Trust Center with copyable `lsof` offline check command.
- Expanded plain-English Startup Item vendor explanations.
- Regression tests expanded to **60 tests**.

## `v1.2.0 (Build 3)` — 2026-12-27
- `"Explain My Mac"` transparent `0–100` Mac Health Score with 5 weighted sub-scores.
- Multi-resolution `2 min / 15 min / 1 hour / 24 hours` timeline buffer.
- `"What's Changed?"` baseline comparison, per-app rolling Behavior Profiles, Root Cause Confidence/Evidence, and 90-second Before-and-After Verification.
- Unified Everyday / Technical mode switch; regression tests expanded to **52 tests**.

## `v1.1.0 (Build 2)` — 2026-12-27
- Pure `TelemetryMath.swift` module with PID-reuse detection and per-interface network counters.
- Live Data Quality pill (`Calibrating / Live / Delayed / Stale / Paused`), explicit `(Estimate)` and `Thermal State` labels, ClearTask self-overhead readout, restricted-process count, and VoiceOver / `Reduce Motion` polish.
- Zero-dependency regression test suite introduced (**35 tests**).

## `v1.0.0 (Build 1)` — 2026-12-27
- Initial release: plain-English health summary, Smart App Grouping, Safe Quit / Force Quit / Protected System Process Guard, Live Charts, Read-Only Startup Items, Alerts with Quiet Hours & Daily Check-In picker, Menu Bar mini-monitor, AMOLED True Black theme, and `?` help popovers on every item.
