# ClearTask End-User Guide

- **Version:** `v2.11.1 (Build 24)`
- **Architectures:** Apple Silicon (`arm64`) and Intel (`x86_64`) separate packages
- **Release Track:** Public Open-Source
- **Release Date:** `2026-12-31`
- **System Requirement:** macOS 13.0 (Ventura) or newer
- **Privacy:** 100% offline — zero cloud accounts, analytics, ads, or network requests
- **Source & Releases:** [github.com/amolvbharambe/ClearTask](https://github.com/amolvbharambe/ClearTask) • [Releases](https://github.com/amolvbharambe/ClearTask/releases)

---

## 1. What's New in `v2.11.1 (Build 24)`
- **`SMCPowerReader` Non-Float Key Caching:** `loadKeyMeta` now caches any non-4-byte or non-`"flt "` `PSTR`/`PDTR` key as unsupported immediately so ClearTask never re-polls incompatible SMC keys every second.
- **Secondary GitHub Actions Runner Picker:** Added a manual `workflow_dispatch` `runner` selector to `.github/workflows/build.yml` (`macos-15` default, plus `macos-14`, `macos-latest`, and `macos-15-intel`) and raised job timeout to `15m`.
- **Preserves `v2.11.0` Live 1-Second Power:** Zero-`sudo` `AppleSMC` (`PSTR` whole-Mac + `PDTR` DC-in watts), 3-way **`Live SMC | Chip | Standard`** switcher, M4+ restricted-CPU fallback to live `PSTR` with live `GPU (nJ)` shown separately, and all **180** regression assertions.

---

## 2. How to Install & Upgrade
1. **Check your Mac chip:** Apple menu → **About This Mac**.
   - Apple M1 / M2 / M3 / M4 → download `ClearTask_v2.11.1_Build24_macOS_AppleSilicon.dmg`.
   - Older Intel Mac → download `ClearTask_v2.11.1_Build24_macOS_Intel.dmg`.
2. **Install:** Double-click the `.dmg`, then drag `ClearTask_v2.11.1_Build24_macOS_<Arch>.app` into your **Applications** folder.
3. **First launch (ad-hoc signed build):** Local and open-source builds do not carry a paid Apple Developer ID. If macOS Gatekeeper warns on first open, **right-click the app → Open → Open**, or open **System Settings → Privacy & Security → Open Anyway**.
4. **Upgrading:** Quit the running older copy (`Cmd + Q`), move the older versioned `.app` inside `/Applications` to a timestamped Trash folder (or Trash), copy the newer stamped `.app` into `/Applications`, and launch it. Because the `.app` filename includes the version and build, macOS may ask once to re-allow **Notification permission** (and re-enable opt-in **Start at Login**) after upgrading.

---

## 3. How to Uninstall Cleanly
1. Quit ClearTask (from **Menu Bar → Quit** or `Cmd + Q`).
2. Drag the `ClearTask_v*.app` bundle from **Applications** to **Trash**.
3. *(Optional)* Remove saved local preferences in Terminal:
   `defaults delete com.amolvbharambe.cleartask`
4. *(Optional)* If you opted in to Local 7-Day Trend Storage, delete `~/Library/Application Support/ClearTask/trends_7d.json` (or click **Delete Saved History** inside **Settings → Performance Controls** first).

---

## 4. Complete Feature Walkthrough
- **Overview (`Cmd + 1`):** Transparent `0–100` Mac Health Score (`Calm` / `Busy` / `Heavy`), 5 weighted sub-scores, Data Confidence badge, **5 customizable cards** (`Processor`, `Active Memory`, separate **`Disk & Drives`** with multiple disks, separate **`Internet & Networks`** with multiple interfaces, and **`Live Power`** in real measured Watts), Quick Info Strip, Live CPU Sparkline, Worst Moment pill, and Top 5 Apps.
- **Apps & Tasks (`Cmd + 2`):** Searchable, filterable list (`All / Apps / Background / System`) with **Smart App Grouping** (merges browser tabs & helper processes), expandable PIDs, **Everyday vs. Technical Mode**, rolling **App Behavior Profiles**, **Quit Gently** first, red **Force Quit**, and **Protected System Process Guard**.
- **Explain My Mac / Advisor (`Cmd + 3`):** Multi-signal Root Cause correlation (CPU, Disk I/O, Memory Pressure, Thermal State), *What's Changed?* baseline comparison, **90-second Before-and-After Verification** after quitting apps, **Worst Moments This Session**, and **Safe Restart Checklist & Frozen App Rescue**.
- **Live Charts (`Cmd + 4`):** Multi-range rolling graphs (`2 min / 15 min / 1 hour / 24 hours`) for CPU, Memory Pressure + Swap, **Live Power (`W`)** (with `Live SMC | Chip | Standard` switcher and bucket wait hints), separate **Disk Read/Write + all mounted disks**, and separate **Internet & Networks per-interface speeds** (`Wi-Fi`, `Ethernet`, `Hotspot`, plus VPN `utun*` listed separately to avoid double-counting) with `NWPathMonitor` status.
- **Startup Items:** Read-only viewer for `LaunchAgents` and `LaunchDaemons` with plain-English explanations and a shortcut to **System Settings → General → Login Items**.
- **Diagnostics & Reports (`Cmd + 5`):**
  - **6-Step Check:** Quick pass over CPU, Memory/Swap, Storage, Thermal, Startup, and Score.
  - **Battery:** Measured `AppleSmartBattery` health/cycles, live `PSTR` / `PDTR` tiles (when `mode != .standard`), and **Sleep / Overnight Battery Drain Tracker**.
  - **Storage (Read-Only):** External Drives + on-demand home-folder sizing, **Scan Completeness & Timestamp**, **Largest Files Found**, **Old Downloads (30+ days)**, and **Duplicate File Candidates** (size pre-filter + streaming SHA-256, identification only — never deletes files).
  - **Export Report:** `HTML`, `TXT`, or `JSON` with live preview and default-ON username/home-path redaction.
  - **Compare:** Side-by-side diff of two saved ClearTask JSON reports.
- **Alerts & Reminders:** Optional High-Usage Alerts (CPU/Memory thresholds + cooldown), **Quiet Hours** time picker, **Daily Check-In** local notification picker, and test button.
- **Privacy & Trust Center:** Full breakdown of what ClearTask reads, never reads, stores locally, **Action Safety Log** (Quit / Force Quit / PID-revalidation blocks / `EPERM`), and copyable `lsof` offline proof command.
- **Tips & Tricks:** Plain-English myth-busters + offline **"What Is This Process?"** quick lookup dictionary.
- **Settings (`Cmd + ,`):**
  - **10 Quick-Select Themes** (including **AMOLED True Black `#000000`**), **8 Quick-Select Accent Swatches**, and a collapsible **Customize Full Color Palette** editor with contrast check, saved presets (`.json`), and Reset Colors.
  - **Larger Text Mode** and **Customizable Overview Dashboard**.
  - **Performance Controls:** Refresh Speed (`Slow 5s / Normal 2s / Fast 1s`), Pause, Low-Power/Reduced-Motion, **Monitoring Mode** (`Eco Smart-Throttled` vs. `Classic Direct Polling`), **Live Power Source** (`Live System 1s • AppleSMC PSTR` default on Apple Silicon, `Live Chip 1–2s • IOReport`, or `System Load ~60s AC • Standard`), **Auto-Slow When Hidden / Battery < 20%**, **Menu Bar Only** launch, opt-in **Start at Login** (`SMAppService`), and optional **7-Day Local Trend Storage**.
- **Menu Bar Mini-Monitor:** Live `CPU% • RAM%` readout with health dot, **Live Power (`W`)** strip, `Auto-Slow (5s)` badge, and quick-verdict popover (lazily mounted in Eco mode).

---

## 5. Keyboard Shortcuts & App Menu
- `Cmd + 1`: Open Overview dashboard
- `Cmd + 2`: Open Apps & Tasks
- `Cmd + 3`: Open Explain My Mac
- `Cmd + 4`: Open Live Charts
- `Cmd + 5`: Open Diagnostics & Reports
- `Cmd + 6`: Open End-User Guide
- `Cmd + ,`: Open Settings
- `Shift + Cmd + ?`: Open End-User Guide from Help menu
- `Cmd + R`: Refresh readings immediately
- `Cmd + P`: Pause / Resume live monitoring
- **Help menu:** Quick links to End-User Guide, Tips & Tricks, Recent Changes, Version History, Privacy & Trust Center, and About.

---

## 6. Troubleshooting & FAQ
- **Why do some system processes show limited counters?** ClearTask runs as a standard non-admin user with zero `sudo` or Full Disk Access prompts. Root and SIP-protected services hide internal counters on macOS.
- **What is the difference between Live SMC, Chip, and Standard Power?** **Live SMC (`AppleSMC PSTR/PDTR`)** reads real whole-Mac system and DC-in wattage every **1 second** with zero `sudo` (works on M4 Pro even when Apple restricts CPU `IOReport` channels). **Chip (`IOReport`)** reads `CPU + GPU + ANE` where macOS exposes them (falling back to `PSTR` + live `GPU` on M4+). **Standard (`AppleSmartBattery`)** uses strictly public APIs (~60s batch on AC). Switch anytime in **Settings**, **Live Charts → Power**, or **Diagnostics → Battery**.
- **Why is `kernel_task` using lots of CPU?** macOS uses `kernel_task` to cool the chip down when warm. Never try to quit it — check vents and close heavy apps.
- **Is high Active Memory bad?** Not automatically. Focus on **Memory Pressure** (`Green / Yellow / Red`) and **Swap** rather than raw GB alone.
- **Why do longer chart views (`15 min`, `1 hour`, `24 hours`) show "Calibrating" at first?** Multi-minute views group readings into wider time buckets (for example, `10-minute` buckets on `24 hours`) and need 2 buckets before drawing a line. Click **`2 min`** to see live lines immediately.
- **How do I prove ClearTask is 100% offline?** While ClearTask is open, run: `lsof -nP -i -a -p $(pgrep -x ClearTask | head -n1)` — empty output confirms zero open network sockets.
- **How do I reset colors or settings safely?** Open **Settings (`Cmd + ,`)** → **Reset Custom Colors** or **Reset to Defaults**. Your Mac files and other apps are never touched.
- **Need to verify downloads?** Compare the `.dmg` SHA-256 hash with `SHA256SUMS_v2.11.1_Build24.txt`.
