# Release Acceptance Checklist

Complete this checklist for each major ClearTask release before labeling it fully hardware-validated.

**Active Feature Release:** `v2.7.0 (Build 17)` *(code updated; awaiting build/test/CI)* · **Previous Live Verified:** `v2.6.1 (Build 16)` (`PID 60170`: `106,416 KB` RSS, `183M` flat `top MEM`, `2.6%–4.4%` CPU, `0` sockets) · **Updated:** `2026-12-30`

## Build, Audit & Automated Checks (`v2.7.0 Build 17`)
- [ ] `bash Tests/run_tests.sh` exits `0` (**`137 passed, 0 failed`** expected)
- [ ] `build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly
- [ ] `lipo -archs` confirms `arm64` slice and `x86_64` slice independently
- [ ] `SHA256SUMS_v2.7.0_Build17.txt` and `release_manifest_v2.7.0_Build17.json` generated
- [ ] `releaseguard audit` reports `0 FAIL` on public source tree (`PASS: 0 FAIL, 5 WARN` — expected `@2x.png` Retina filename false positives)
- [ ] GitHub Actions CI run passes green on `main` (`macos-15`)
- [ ] Interactive `v2.7.0` checks: Live Power (`W`) on AC (`~43.9 W` / `90 W adapter` on `Mac16,7`) & unplugged on battery, separate **Disk & Drives** & **Internet & Networks** cards, multiple mounted disks (USB/SD/DMG), and multiple networks / VPN `utun*` separation

## Verified `v2.6.0 (Build 15)` Soak Baseline (`2026-12-30 00:57–01:02 IST`)
- [x] **25-hour continuous runtime check (`PID 99755`, `/Applications/ClearTask_v2.6.0_Build15_macOS_AppleSilicon.app`):** `ELAPSED 01-01:01:34`, **`RSS 90,048 KB` (~`88 MB`, down −47% from `170,128 KB` launch)**, **`top MEM 228–232M` footprint**, **`3.9%–6.5%` live 2s CPU (`~4.8%` lifetime avg: `72:25.82` CPU time / `25h`)**, and **`0` open network sockets** (`lsof`).

## Build, Audit & Automated Checks (`v2.6.1 Build 16`)
- [ ] `bash Tests/run_tests.sh` exits `0` (**`124 passed, 0 failed`** expected)
- [ ] `build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly
- [ ] `lipo -archs` confirms `arm64` slice and `x86_64` slice independently
- [ ] `SHA256SUMS_v2.6.1_Build16.txt` and `release_manifest_v2.6.1_Build16.json` generated
- [ ] `releaseguard audit` reports `0 FAIL` on public source tree (`PASS: 0 FAIL, 5 WARN` — expected Apple `@2x.png` icon filename false positives)
- [ ] GitHub Actions CI run passes green on `main` (`macos-15`)
- [ ] Offline verification: `lsof -nP -i -a -p $(pgrep -x ClearTask | head -n1) || echo "0 open network sockets"` confirms **`0 open network sockets`** on `v2.6.1`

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
- [x] **24–72 hour stability soak (`v2.6.0` 25h verified `2026-12-30`):** `PID 99755`, `01-01:01:34` elapsed, `90,048 KB` RSS (`228–232M` `top MEM`), `3.9%–6.5%` live CPU (`~4.8%` lifetime avg), `0` open sockets *(re-run after 72h on `v2.6.1` if desired)*
- [ ] Gatekeeper first-open behavior on a fresh Mac (`Right-click → Open`) and clean upgrade between version-stamped `.app` bundles
