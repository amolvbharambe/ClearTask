# Changelog

## `v2.1.0 (Build 6)` — 2026-12-27
- Added **Worst Moments This Session** recorder (top 5 lowest Health Score dips, coalesced within 60-second windows) inside Explain My Mac and Overview.
- Added **Sleep / Overnight Battery Drain Tracker** using standard macOS sleep/wake notifications inside Diagnostics → Battery.
- Added **"What Is This Process?"** offline quick lookup inside Tips & Tricks.
- Added **Compare Two Saved JSON Reports** (`Before vs. After` diff) inside Diagnostics → Compare.
- Added live GitHub link in About & README, **response/reporting SLA** in `SECURITY.md`, and **GitHub Actions CI** (`.github/workflows/build.yml`).
- Regression tests expanded to **75 tests**.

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
