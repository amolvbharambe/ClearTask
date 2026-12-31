# ClearTask

**Understand your Mac. Find what's slowing it down. Take control safely.**

[![Repository](https://img.shields.io/badge/GitHub-amolvbharambe%2FClearTask-blue)](https://github.com/amolvbharambe/ClearTask)
[![Releases](https://img.shields.io/badge/Releases-macOS_DMGs-green)](https://github.com/amolvbharambe/ClearTask/releases)
[![Build & Test](https://github.com/amolvbharambe/ClearTask/actions/workflows/build.yml/badge.svg)](https://github.com/amolvbharambe/ClearTask/actions/workflows/build.yml)

ClearTask is a **100% offline, native macOS Task Manager** built with pure Swift 5, SwiftUI, and AppKit — zero third-party packages, zero cloud accounts, and no Xcode project required. It translates macOS system metrics into calm, everyday English while keeping technical details one toggle away.

> **Source & Downloads:** [github.com/amolvbharambe/ClearTask](https://github.com/amolvbharambe/ClearTask) • [Latest Releases](https://github.com/amolvbharambe/ClearTask/releases)  
> Personal open-source project developed independently on personal time and hardware. Not affiliated with, endorsed by, or representative of Apple Inc. or any employer.

---

## Key Features (`v2.11.3 Build 26`)
- **macOS 15 CI Compatibility (`v2.11.3`):** Detects whether `diskutil image create from` supports `--volumeName` before using it, falling back cleanly to `hdiutil create -volname` on macOS 13–15.
- **Guide Export Naming (`v2.11.2`):** Defaults **Save Guide (.md)** to `ClearTask_End_User_Guide_vX.Y.Z_BuildN.md` (matches release asset naming automatically) and adds tracked root `USER_GUIDE.md`.
- **SMC Key Caching & CI Runner Choice (`v2.11.1`):** Caches non-4-byte / non-`"flt "` `AppleSMC` keys as unsupported on first probe (zero wasted polling) and adds a manual GitHub Actions runner selector (`macos-15` / `macos-14` / `macos-latest` / `macos-15-intel`).
- **Real 1-Second Live Whole-Mac Power (`v2.11.0`):** Zero-`sudo` `AppleSMC` reader (`SMCPowerReader.swift`) displays real `PSTR` (whole-Mac watts) and `PDTR` (DC-in watts) every 1 second — verified on `Mac16,7` / `macOS 27.3.0` — with a 3-way **`Live SMC | Chip | Standard`** switcher across **Settings**, **Live Charts**, and **Diagnostics → Battery** (falls back to live `PSTR` in `Chip` mode when M4+ restricts CPU/ANE/DRAM `mJ` counters).
- **Honest M4+ Live GPU + System Load Fallback (`v2.10.1`):** Detects zero-restricted `mJ` CPU/ANE/DRAM `IOReport` channels on M4 / newer macOS, automatically headlines real whole-Mac `AppleSmartBattery` **System Load** while keeping live `1–2s` **GPU (`nJ`)** watts visible separately, and explains multi-minute chart bucketing clearly.
- **Live 1–2s Chip Power Mode (`v2.10.0`):** Optional dynamic zero-`sudo` `IOReport` reader displaying Apple Silicon **CPU / GPU / ANE** (+ optional **DRAM**) watts every 1–2s right alongside whole-Mac `AppleSmartBattery` System Load — with a **Live Chip vs. Standard** switcher in **Settings**, **Live Charts**, and **Diagnostics → Battery** (automatic fallback if unavailable).
- **Reliability & Deep Audit Polish (`v2.9.0`):** Adds non-APFS (`FAT32`/`exFAT`/`DMG`) free-space fallback, instant `0.8s` AC/charging plug state sync, automatic notification-permission refresh on app return, exact `25,000`-item storage cap check, defensive `proc_listallpids` bounds guard, and red save-error feedback in **User Guide**.
- **Live Power Freshness (`v2.8.1`):** Polls `AppleSmartBattery` every `0.8s` (no extra `4s` AC cache lag in Eco mode) and displays exact macOS SMC `UpdateTime` freshness (`SMC Xs ago (~60s)`) across Overview, Menu Bar, Live Charts, and **Diagnostics → Battery** with higher-contrast orange chart lines.
- **Menu Bar Live Power (`W`), Smart Badges & Enriched Exports:** Shows live wattage right inside the Menu Bar popover, `Low Data` / `Hotspot` badges on **Overview → Internet & Networks**, `High Battery Power Draw` & `Low External Drive` warnings in Advisor, **Clear Checks** in Safe Restart Checklist, and includes Live Power / Mounted Disks / Networks in `HTML`, `TXT`, and `JSON` report exports.
- **Live Power Consumption (`W`):** Displays real measured **System Load (`W`)**, **Adapter Input / Rated (`W`)**, **Battery Flow (`±W`)**, **Voltage (`V`)**, and **Current (`mA`)** from `AppleSmartBattery` / `PowerTelemetryData` (zero `sudo`, guards `TimeRemaining=65535`), with an optional **Live Power (`W`)** chart while keeping per-app Power Drain honestly labeled `(Estimate)`.
- **Separate `Disk & Drives` and `Internet & Networks` Cards:** Splits the combined card into two independent customizable Overview cards (`5` total; existing saved `diskNet` layouts migrate automatically).
- **Multiple Disks & Multiple Networks:** Lists internal + external/removable disks (deduplicating APFS system mounts) inside **Overview**, **Live Charts**, and **Diagnostics → Storage**; shows per-interface live Download/Upload speeds (`Wi-Fi`, `Ethernet`, `Hotspot`, plus separate VPN `utun*` tunnels excluded from physical totals to avoid double-counting) inside **Overview** and **Live Charts**.
- **Auto-Slow Battery Saver & Menu Bar Badge:** Automatically slows polling to `5s` when the main window is hidden/minimized/closed or battery is `< 20%` (unless High-Usage Alerts are enabled), with a Settings toggle and live **`Auto-Slow (5s)`** pill inside the Menu Bar popover.
- **Menu Bar Only Launch & Opt-In `"Start at Login"`:** Launches quietly into the top menu bar (guarded so the icon stays enabled) plus opt-in macOS 13+ `SMAppService` Login Item toggle (strictly OFF by default, zero admin rights).
- **Saved Custom Color Presets (`.json`):** Name and save up to 10 custom palettes locally, Apply/Delete, and Export/Import `.json` palette files with safe filename sanitization (preserved across Reset to Defaults).
- **Low-CPU Overview & Charts in Default Eco Mode (`v2.5.2`):** Default Eco mode skips heavy progress-bar animations and chart polygon fills (plus a lighter 2-row `HStack`/`VStack` card grid and medium icon interpolation) to cut Overview CPU from ~`20%` down to ~`3.7–5.2%` and RAM by ~`129 MB` (`~234 MB → ~107 MB`), while Classic mode keeps full animations and fills.
- **Event-Driven Running-Apps Cache (`v2.5.1`):** Replaces per-tick `NSWorkspace.shared.runningApplications` LaunchServices IPC polling in Eco mode with instant `didLaunch`/`didTerminate` notification caching (Classic mode keeps direct polling; manual Refresh rebuilds immediately).
- **Low-CPU SwiftUI Redraw Isolation & Monitoring Mode Toggle:** Isolates `WindowGroup`, `MainRootView`, `About`, and `Settings` from 2-second monitor updates so static tabs stay calm; lets users toggle between **Eco Smart-Throttled** (default) and **Classic Direct Polling** inside **Settings → Performance Controls**.
- **10 Quick-Select Themes, 8 Accent Swatches & Full Custom Color Palette:** Keeps `System`, `Light`, `Dark`, and **AMOLED True Black (`#000000`)**, adds `Ocean Midnight`, `Forest Slate`, `Nord Frost`, `Warm Paper`, `Plum Dusk`, and `High Contrast`, 8 accent swatches + custom picker, and a full color-palette editor with live WCAG contrast check and **Reset Custom Colors**.
- **Native macOS App Menu Bar & Version-Matched End-User Guide:** Direct **`ClearTask → Settings…` (`Cmd + ,`)** and full **`Help`** menu (`End-User Guide` on `Shift + Cmd + ?`, `Tips & Tricks`, `Recent Changes`, `Version History`, `Privacy & Trust Center`, `About`). In-app guide dynamically tracks the live Version/Build/Arch with install/upgrade/uninstall steps, feature walkthrough, FAQ, and Markdown copy/export.
- **Low-CPU & Steady-Memory Monitoring (`v2.4.1`):** Per-PID static metadata caching (keyed by PID + start time + name), `autoreleasepool` draining on background scans, 10-second throttling for slow disk/battery sensors, lazy Menu Bar popover mounting, and pause-aware header status timer.
- **Read-Only Storage Drill-Down & Duplicate Candidates:** Inside **Diagnostics → Storage**, shows Last Scan Timestamp, split Scan Completeness badge (`Complete`, `25,000-file folder cap`, or `60-file SHA-256 cap`), items-inspected count, **Largest Files Found** (top 15 ≥ 1 MB), **Old Downloads** (`30–89 days` and `90+ days` untouched), and **Duplicate File Candidates** (exact byte size + streaming `SHA-256`, `1 MB – 250 MB`, identification only — zero auto-deletion).
- **Correlation-Aware Root Causes:** Correlates CPU, Disk I/O, Memory Pressure, and Thermal State per app with matched signal pills and evidence timestamps.
- **Richer App Profiles & Calm Notices:** Adds Avg/Peak Disk I/O, Avg Wake-ups/sec, and Runtime since launch — plus calm *"no immediate action necessary"* notes when memory grows while Pressure stays Green.
- **PID & Start-Time Revalidation Guard:** Re-verifies exact PID, kernel start timestamp, and process name right before `Quit Gently` / `Force Quit` so a reused PID is never hit, logged inside **Privacy & Trust → Action Safety Log**.
- **Health Score Data Confidence (`High / Medium / Low`):** Excludes unavailable metrics instead of silently scoring `100`, softens healthy-uptime penalties, and flags restricted `root`/SIP visibility honestly.
- **"Explain My Mac" Health Score (`0–100`):** Weighted, transparent score across Processor (`30%`), Memory Pressure (`30%`), Free Storage (`15%`), Thermal State (`15%`), and Power/Uptime (`10%`) — plus *why* the score changed.
- **Worst Moments This Session:** Automatically records the top 5 lowest Health Score dips (grouped by 60-second windows) so you can see what slowed your Mac down even after it cools back down.
- **Sleep / Overnight Battery Drain Tracker:** Measures battery % drop between macOS sleep and wake events (no `sudo` needed) inside **Diagnostics → Battery**.
- **"What Is This Process?" Quick Lookup:** Offline dictionary inside **Tips & Tricks** explaining cryptic Activity Monitor names (like `bird`, `mds_stores`, `trustd`, `kernel_task`) even when not running.
- **Before-vs-After Report Compare:** Load any two saved ClearTask JSON reports side by side inside **Diagnostics → Compare**.
- **External Drives & Mount Health Card:** Lists USB drives, SD cards, external SSDs, and mounted DMGs with free space warnings (read-only, never auto-ejects).
- **Network Connection State Card:** Uses Apple's local `NWPathMonitor` to show `Wi-Fi / Ethernet / Hotspot / Offline / Low Data Mode` — zero packet reading.
- **Opt-In Local 7-Day Trend Storage:** OFF by default; saves 10-minute downsampled buckets to `~/Library/Application Support/ClearTask/trends_7d.json` (`0600`, auto-pruned to 7 days, one-click delete).
- **Safe Restart Checklist & Frozen App Rescue:** Interactive app-saving checklist plus plain-English steps for spinning beachballs (`Wait 60s → Quit Gently → Cmd+Option+Esc`).
- **Plain-English Labels & Dual Modes:** Switch seamlessly between **Everyday Mode** (*Processor Power*, *Active Memory*, *Power Drain (Estimate)*) and **Technical Mode** (`PID`s, threads, `root`, active network interfaces, scan time in `ms`).
- **Customizable Overview Dashboard:** Reorder (`↑`/`↓`) or hide metric cards (always keeps at least 1 card visible) and toggle the Quick Info Strip, Live CPU Sparkline, and Top 5 Apps list.
- **Smart App Grouping & Profiles:** Groups browser tabs and app helpers under one row (expandable to inspect individual `PID`s), plus rolling per-app Behavior Profiles (`Avg/Peak CPU & Memory`, unusual-spike check).
- **What's Changed? & Before-and-After Verification:** Compares live load against your earlier baseline and watches **90 seconds** after you quit an app to report honestly whether performance actually improved.
- **Multi-Range Timelines (`2 min / 15 min / 1 hour / 24 hours`):** Low-memory rolling ring buffer in RAM (`< 100 KB`).
- **Diagnostics Hub:**
  - **6-Step Guided Mac Performance Check**
  - **Battery Intelligence** (measured `AppleSmartBattery` cycles & capacity vs. estimated app Power Drain)
  - **Read-Only Storage Intelligence** (on-demand home folder sizing, capped safely, zero deletion)
  - **One-Click Report Export (`HTML / TXT / JSON`)** with HTML escaping and default-ON username/home-path privacy redaction + live preview
  - **Compare Two Saved JSON Reports** side by side
- **Safe Controls:** **Quit Gently** first (`terminate`/`SIGTERM`), **Force Quit** behind a red confirmation warning, and **Protected System Process Guard**.
- **Read-Only Startup & Login Items Viewer:** Lists `LaunchAgents` & `LaunchDaemons` and links safely to **System Settings → General → Login Items**.
- **Privacy & Trust Center:** Full breakdown of what ClearTask reads, never reads, stores locally, and a copyable `lsof` command to verify zero network sockets yourself.
- **Alerts & Menu Bar Quick Verdict Panel:** High-usage alerts with cooldown, custom Quiet Hours, Daily Check-In local notification picker, and a live menu bar popover with `0–100` score, `Auto-Slow (5s)` badge, and jump buttons.
- **Accessibility, Themes & Shortcuts:** 10 quick-select themes (including **AMOLED True Black `#000000`**), 8 accent swatches + custom color palette with contrast check and `.json` presets, **Larger Text** readability mode, VoiceOver labels, `Reduce Motion` support, keyboard shortcuts (`Cmd+1..6`, `Cmd+,`, `Shift+Cmd+?`, `Cmd+R`, `Cmd+P`), and plain-English `?` help on every feature/setting/action.

## Screenshots
See [docs/SCREENSHOTS_GUIDE.md](docs/SCREENSHOTS_GUIDE.md) to add privacy-reviewed captures in `docs/screenshots/`.
<!-- Uncomment once screenshots are added:
![Overview](docs/screenshots/overview.png)
![Explain My Mac](docs/screenshots/explain-my-mac.png)
![Diagnostics](docs/screenshots/diagnostics.png)
![AMOLED Black](docs/screenshots/amoled-dark.png)
![Custom Palette](docs/screenshots/custom-palette.png)
-->

---

## Requirements
- **macOS 13.0 (Ventura) or newer**
- **Apple Command Line Tools** (`xcode-select --install`) — no full Xcode IDE needed

## Build & Run Tests Locally
```bash
# 1. Run all 180 zero-dependency regression tests
bash Tests/run_tests.sh

# 2. Build separate Apple Silicon (arm64) and Intel (x86_64) .app + .dmg + SHA256SUMS + release manifest
bash build.sh
# (Optional: set CLEARTASK_DIST_DIR="/path/to/output" to store binaries outside the repo)

# 3. Launch (example: Apple Silicon)
open "dist/ClearTask_v2.11.3_Build26_macOS_AppleSilicon.app"
```

## Verify Offline Operation
While ClearTask is running, run this read-only Terminal command — `0 open network sockets` confirms zero network connections:
```bash
lsof -nP -i -a -p $(pgrep -x ClearTask | head -n1) || echo "0 open network sockets"
```

## Deliberately Avoided
- No automatic RAM cleaning/purging
- No generic "one-click optimizer" cleaners or auto-killing processes
- No fabricated CPU/GPU °C temperature numbers when public APIs only expose thermal states
- No admin/sudo prompts, cloud accounts, analytics, or telemetry

## Documentation & Policies
- [USER_GUIDE.md](USER_GUIDE.md)
- [CHANGELOG.md](CHANGELOG.md)
- [docs/TECHNICAL_ARCHITECTURE.md](docs/TECHNICAL_ARCHITECTURE.md)
- [docs/PRIVACY_VERIFICATION.md](docs/PRIVACY_VERIFICATION.md)
- [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md)
- [docs/SCREENSHOTS_GUIDE.md](docs/SCREENSHOTS_GUIDE.md)
- [LICENSE](LICENSE) (MIT)
- [SECURITY.md](SECURITY.md)
- [DISCLAIMER.md](DISCLAIMER.md)
- [CONTRIBUTING.md](CONTRIBUTING.md)
- [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
