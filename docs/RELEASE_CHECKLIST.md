# Release Acceptance Checklist

Complete this checklist for each major ClearTask release before labeling it fully hardware-validated.

**Active Feature-Freeze Release:** `v2.6.0 (Build 15)` · **Updated:** `2026-12-27`

## Build, Audit & Automated Checks (`v2.6.0 Build 15`)
- [x] `bash Tests/run_tests.sh` exits `0` (**`116 passed, 0 failed`**)
- [x] `build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly (`2.8M` / `2.9M` DMGs)
- [x] `lipo -archs` confirms `arm64` slice and `x86_64` slice independently
- [x] `SHA256SUMS_v2.6.0_Build15.txt` and `release_manifest_v2.6.0_Build15.json` generated
- [x] `releaseguard audit` reports `0 FAIL` on public source tree (`PASS: 0 FAIL, 5 WARN` — expected Apple `@2x.png` icon filename false positives)
- [x] GitHub Actions CI run passes green on `main` (run `52128976922`, `success`, `macos-15`)
- [x] Offline verification: `lsof -nP -i -a -p $(pgrep -x ClearTask | head -n1)` confirmed **`0` open network sockets** on `v2.6.0` (`PID 71500`)
- [x] Starting Apple Silicon Eco baseline logged (`2026-12-27 20:50 IST`): **`170,128 KB` (~`166 MB`) `RSS` / `4.2%` CPU** at `00:42`

## `v2.6.0` Interactive Feature-Freeze Checks (Pending Manual Run)
- [ ] **Auto-Slow (`Active (5s)`):** Minimize or hide the ClearTask window (with High-Usage Alerts OFF) → verify **Settings → Performance Controls** shows `Active (5s)` and header pill shows `(5s)`
- [ ] **Saved Custom Color Presets (`.json`):** **Settings → Customize Full Color Palette** → save a named preset → **Export `.json`** → **Delete** → **Import Palette (`.json`)…** → confirm colors restore accurately
- [ ] **Read-Only Storage Drill-Down:** **Diagnostics → Storage → Scan My Storage** → verify Scan Completeness badge, Last Scan Timestamp, **Largest Files Found**, **Old Downloads**, **Duplicate File Candidates**, and **Show in Finder**
- [ ] **Version-Matched End-User Guide:** **Help → End-User Guide (`Shift + Cmd + ?`)** confirms live **`v2.6.0 (Build 15)`**, architecture, install/uninstall steps, and **Copy / Save Markdown**
- [ ] **Menu Bar Only & Opt-In `Start at Login`:** Confirm **Start at Login** defaults to OFF; if opting in, verify `SMAppService` status (`Enabled` or `Requires Approval`) and confirm Dock/reopen restores the window when Menu Bar Only is ON
- [ ] **Optional redacted screenshots:** Capture and privacy-review 4 images per `docs/SCREENSHOTS_GUIDE.md` before uncommenting README links

## Hardware & OS Runtime Matrix
- [ ] **Apple Silicon Mac (`arm64`)** — full manual pass across Overview, Apps, Explain My Mac, Charts, Diagnostics, Menu Bar *(baseline launched & idle CPU measured on `Mac16,7`, `macOS 27.3.0`)*
- [ ] **Physical Intel Mac (`x86_64`)** — verify native runtime (compilation and Rosetta smoke tests alone are NOT physical runtime verification!)
- [ ] **RAM configurations:** 4/8 GB Mac (verify pressure colors & Swap), 16 GB+, 32 GB+
- [ ] **macOS versions:** Ventura (`13`), Sonoma (`14`), Sequoia (`15`), latest macOS
- [ ] **Battery-powered MacBook** vs. **Desktop / AC-powered Mac**

## Edge-Case & Reliability Scenarios
- [ ] Almost-full drive (< 10 GB free) shows Heavy storage alert accurately
- [ ] Multiple external drives / SD cards / DMGs mounted & unplugged cleanly
- [ ] Wi-Fi ↔ Ethernet switching and VPN toggling without phantom GB/s spikes
- [ ] **Overnight lid-close sleep drain test (on battery):** leave ClearTask open overnight → wake → verify **Diagnostics → Battery → Sleep / Overnight Battery Drain** records `%` drop accurately
- [ ] Apps opening/closing rapidly & PID reuse guard (revalidation aborts if PID changes)
- [ ] Permission-denied (`root`/SIP) termination displays honest explanation & logs `Denied (EPERM)`
- [x] Monitoring **Pause / Resume** shows `Paused` pill cleanly and drops CPU to **`0.0%`** (verified via `top`)
- [ ] Launching with **Notifications denied** works gracefully without crashing
- [ ] Large home library folder hits 25,000-file cap and displays `Partial (cap reached)`
- [ ] **24–72 hour stability soak (`v2.6.0`):** run `ps -o pid,rss,%cpu,etime,comm -p $(pgrep -x ClearTask | head -n1)` after **24h** (`2026-12-28`) and **72h** (`2026-12-30`) and compare against **`170,128 KB` / `4.2%`** baseline
- [ ] Gatekeeper first-open behavior on a fresh Mac (`Right-click → Open`) and clean upgrade between version-stamped `.app` bundles
