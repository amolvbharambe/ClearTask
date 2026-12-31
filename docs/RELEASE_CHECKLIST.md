# Release Acceptance Checklist

Complete this checklist for each major ClearTask release before labeling it fully hardware-validated.

**Active Release:** `v2.11.3 (Build 26)` *(code edited only — NOT built, tested, audited, or published yet; fixes Run `#52910290026` `macos-15` `diskutil --volumeName` failure)* · **Previous Drafts:** `v2.11.1 (Build 24)` & `v2.11.2 (Build 25)` (both Draft on GitHub — delete after `v2.11.3` goes live) · **Updated:** `2026-12-31`

## Build, Audit & Automated Checks (`v2.11.3 Build 26`)
- [ ] `releaseguard audit` reports `0 FAIL` (`PASS: 0 FAIL, 5 WARN` expected for `@2x.png` Retina filenames)
- [ ] `bash Tests/run_tests.sh` exits `0` (**`180 passed, 0 failed`** expected)
- [ ] `CLEARTASK_DIST_DIR=/Users/abharamb/.gemini/antigravity/scratch/PublicReleases/_local_builds/ClearTask bash build.sh` builds both `.dmg`s cleanly on local macOS 27+
- [ ] Commit, push `v2.11.3` Draft Release + upload assets (incl. `ClearTask_End_User_Guide_v2.11.3_Build26.md`), confirm **GitHub Actions `macos-15` turns green**, publish `v2.11.3`, and delete superseded `v2.11.1` / `v2.11.2` drafts

## Prior Release (`v2.11.2 Build 25`)
- [ ] `releaseguard audit` reports `0 FAIL` (`PASS: 0 FAIL, 5 WARN` expected for `@2x.png` Retina filenames)
- [ ] `bash Tests/run_tests.sh` exits `0` (**`180 passed, 0 failed`** expected)
- [ ] `CLEARTASK_DIST_DIR=/Users/abharamb/.gemini/antigravity/scratch/PublicReleases/_local_builds/ClearTask bash build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly
- [ ] Optional: publish `v2.11.2` later when ready (or keep `v2.11.1` live and include this in the next feature release)

## Prior Release (`v2.11.1 Build 24`)
- [x] `releaseguard audit` completed by user (no errors reported; raw `0 FAIL, 5 WARN` line not pasted in chat yet)
- [x] `bash Tests/run_tests.sh` completed by user (`180` assertions expected; raw line count not pasted in chat yet)
- [x] `CLEARTASK_DIST_DIR=/Users/abharamb/.gemini/antigravity/scratch/PublicReleases/_local_builds/ClearTask bash build.sh` completed by user (`arm64` + `x86_64` `.app` + `.dmg` bundles)
- [x] Pruned older local builds (`v2.8.*`, `v2.9.*`, `v2.10.*`) via timestamped Trash (completed by user)
- [x] Exported version-stamped End-User Guide (`ClearTask_End_User_Guide_v2.11.1_Build24.md`, + optional PDF) into `_local_builds/ClearTask/` (confirmed by user)
- [x] Committed Public changes & reviewed dry-run `~/.gemini/bin/releaseguard publish "/Users/abharamb/.gemini/antigravity/scratch/PublicReleases/ClearTask" "v2.11.1"` + live `Mac16,7` UI spot-check confirmed by user (`2026-12-31`)
- [x] Pushed `v2.11.1` Draft Release, uploaded all assets, and published **`v2.11.1`** live on GitHub (confirmed by user `2026-12-31`)
- [x] Added tracked root `USER_GUIDE.md` (linked in `README.md`) for future Low-Token Public Releases
- [ ] Optional: test `.github/workflows/build.yml` **Run workflow** dropdown (`macos-14` / `macos-latest` / `macos-15-intel`)

## Prior Release (`v2.11.0 Build 23`)
- [ ] `releaseguard audit` reports `0 FAIL` on public source tree (`PASS: 0 FAIL, 5 WARN` expected for `@2x.png` Retina filenames)
- [ ] `bash Tests/run_tests.sh` exits `0` (**`180 passed, 0 failed`** expected)
- [ ] `CLEARTASK_DIST_DIR=/Users/abharamb/.gemini/antigravity/scratch/PublicReleases/_local_builds/ClearTask bash build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly
- [ ] Interactive spot-check: live 1s **AppleSMC `PSTR`** + **`PDTR` DC-In**, 3-way **`Live SMC | Chip | Standard`** switcher (`Chip` falls back to live `PSTR` + shows GPU `nJ` on M4+), `24 hours` bucket hint, and `0` open sockets (`lsof`)

## Prior Release (`v2.10.1 Build 22`)
- [ ] `releaseguard audit` reports `0 FAIL` on public source tree (`PASS: 0 FAIL, 5 WARN` expected for `@2x.png` Retina filenames)
- [ ] `bash Tests/run_tests.sh` exits `0` (**`168 passed, 0 failed`** expected)
- [ ] `CLEARTASK_DIST_DIR=/Users/abharamb/.gemini/antigravity/scratch/PublicReleases/_local_builds/ClearTask bash build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly
- [ ] Interactive spot-check: real whole-Mac `System Load` headline + live `GPU W` badge + `Restricted` CPU/ANE labels + `24 hours` bucket hint + `0` open sockets (`lsof`)

## Prior Release (`v2.10.0 Build 21`)
- [ ] `releaseguard audit` reports `0 FAIL` on public source tree (`PASS: 0 FAIL, 5 WARN` expected for `@2x.png` Retina filenames)
- [ ] `bash Tests/run_tests.sh` exits `0` (**`162 passed, 0 failed`** expected)
- [ ] `CLEARTASK_DIST_DIR=/Users/abharamb/.gemini/antigravity/scratch/PublicReleases/_local_builds/ClearTask bash build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly
- [ ] Interactive spot-check: **Live Chip (`1–2s • IOReport`)** ticks smoothly across Overview, Menu Bar, Live Charts, and Diagnostics → Battery; **Standard (`AppleSmartBattery`)** toggle works cleanly; `0` open network sockets (`lsof`)

## Prior Release (`v2.9.0 Build 20`)
- [x] `releaseguard audit` reports `0 FAIL` on public source tree (**`PASS: 0 FAIL, 5 WARN`** — expected `@2x.png` Retina false positives)
- [x] `bash Tests/run_tests.sh` exits `0` (**`149 passed, 0 failed`**)
- [x] `CLEARTASK_DIST_DIR=/Users/abharamb/.gemini/antigravity/scratch/PublicReleases/_local_builds/ClearTask bash build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly (zero warnings/errors; clean `diskutil` progress logging)
- [x] `lipo -archs`, `codesign --verify --deep --strict`, `hdiutil verify` (`VALID`), and `shasum -a 256 -c` (`OK`) passed
  - `AppleSilicon.dmg` (`2,464,256 B`): `aa67acdaa64dfd514f3a444d45ae59b1a828f3baa06350ccff74181566431131`
  - `Intel.dmg` (`2,561,536 B`): `c420bcf09d1004216bfada82f5d21505b65f8dc95d607e92fa7e8938a1f4b84b`
- [x] Pruned local build folder to latest 2 builds (`v2.8.1` + `v2.9.0`); `v2.8.0` moved to `~/.Trash/ClearTask_old_20261230_122345/public_dist/`
- [x] Host live verification (matching Personal `v2.9.0 Build 20` `arm64`, `PID 71721`, `2026-12-30 12:24:01 IST`): `ps %CPU 4.5%`, `RSS 121,648 KB` (~`119 MB`), `top -l 3 -s 2`: **`0.0% / 3.1% / 6.1%` CPU**, **`194–199M` MEM**, **`0 open network sockets`** (`lsof`)
- [x] `ioreg` power baseline: `SystemLoad = 36,183 mW` (`36.2 W`), `UpdateTime = 1798613618` (`12:23:38 IST`), `TimeRemaining = 65535` (sentinel guarded)
- [ ] Interactive UI spot-checks + do NOT `git push` or run `gh release create` until confirmed by user

## Prior Release (`v2.8.1 Build 19`)
- [x] `releaseguard audit` reports `0 FAIL` on public source tree (**`PASS: 0 FAIL, 5 WARN`** — expected `@2x.png` Retina false positives)
- [x] `bash Tests/run_tests.sh` exits `0` (**`145 passed, 0 failed`**)
- [x] `CLEARTASK_DIST_DIR=/Users/abharamb/.gemini/antigravity/scratch/PublicReleases/_local_builds/ClearTask bash build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly (zero warnings/errors)
- [x] `lipo -archs`, `codesign --verify --deep --strict`, `hdiutil verify` (`VALID`), and `shasum -a 256 -c` (`OK`) passed
  - `AppleSilicon.dmg` (`2,465,280 B`): `6cd1e70592b2e522940db81ce41503f261da238bade3cd99795ede33cab358b4`
  - `Intel.dmg` (`2,562,048 B`): `e6e9ec35a7af4dd614de85db40d4455947b817fc7f8b5d2f13f424b26e1e5251`
- [x] Pruned local build folder to latest 2 builds (`v2.8.0` + `v2.8.1`); `v2.7.0` moved to `~/.Trash/ClearTask_old_20261230_121646/public_dist/`
- [x] Host live verification (matching Personal `v2.8.1 Build 19` `arm64`, `PID 70031`, `2026-12-30 12:17:00 IST`): `RSS 117,936 KB` (~`115 MB`), `top -l 2 -s 2`: **`0.0% / 3.0%` CPU**, **`197M` MEM**, **`0 open network sockets`** (`lsof`)
- [x] Live Power SMC cadence verified: `AppleSmartBattery.UpdateTime` ticked at `:38` every 60s (`12:11:38` `26.1→33.3 W` → `12:12:38` `26.8 W` → `12:13:38` `31.6 W` → `12:16:38` `27.1 W`); cache TTL lowered `4s/2s → 0.8s`; freshness timestamps added across Overview, Menu Bar, Live Charts & Diagnostics → Battery
- [ ] Interactive UI spot-check + do NOT `git push` or run `gh release create` until confirmed by user

## Prior Release (`v2.8.0 Build 18`)
- [x] `releaseguard audit` reports `0 FAIL` on public source tree (**`PASS: 0 FAIL, 5 WARN`** — expected `@2x.png` Apple Retina filename false positives in `build.sh:152–160`; filenames intentionally preserved)
- [x] `bash Tests/run_tests.sh` exits `0` (**`141 passed, 0 failed`**)
- [x] `CLEARTASK_DIST_DIR=/Users/abharamb/.gemini/antigravity/scratch/PublicReleases/_local_builds/ClearTask bash build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly (zero warnings/errors; migrated to `diskutil image create from --format UDZO` with `hdiutil create` fallback for macOS 13–15; `ditto` staging)
- [x] `lipo -archs` confirms `arm64` and `x86_64` slices independently; `codesign --verify --deep --strict` passed on both `.app` bundles
- [x] `hdiutil verify` reports `VALID` on both `.dmg` images (`2.3M` / `2,461,184 B` AppleSilicon, `2.4M` / `2,557,440 B` Intel)
- [x] `SHA256SUMS_v2.8.0_Build18.txt` (`shasum -a 256 -c`: both `OK`) and `release_manifest_v2.8.0_Build18.json` generated
  - `AppleSilicon.dmg`: `bd7874f6559ea9d56ad86226758a61cfc12be98383bd181a299993fd9e80d0c4`
  - `Intel.dmg`: `c9d5be7f623c3c56ba21adff67bc513f682cbb8e96a261bbeebfb592852a0e7b`
- [x] Local build folder pruned to latest 2 builds (`v2.7.0 Build17` + `v2.8.0 Build18`); older `v2.6.1 Build16` moved to `~/.Trash/ClearTask_old_20261230_115344/public_dist/`
- [x] Live host baseline (matching `v2.8.0 Build 18` Personal `arm64` installed at `/Applications/ClearTask_v2.8.0_Build18_macOS_AppleSilicon.app`, `2026-12-30 11:54:12 IST`, `PID 66847`, `ELAPSED 00:18`): `ps %CPU 0.4%`, `RSS 119,952 KB` (~`117 MB`), `top -l 3 -s 2`: **`0.0% / 3.4% / 4.6%` CPU**, **`204–205M` MEM**, `6–7` threads, **`0 open network sockets`** (`lsof -nP -i -a -p 66847`)
- [x] `ioreg` power baseline captured: `SystemLoad = 31,660 mW` (`31.7 W`), `SystemPowerIn = 31,660 mW`, `BatteryPower = 0 mW`, `AdapterDetails.Watts = 90 W`, `ExternalConnected = Yes`, `IsCharging = No`, `Voltage = 12,309 mV`, `Amperage = 0 mA`, `TimeRemaining = 65535` (sentinel guarded)
- [ ] Interactive UI spot-checks: Live Power (`W`) in Overview + Menu Bar popover, separate **Disk & Drives** + multi-disk, separate **Internet & Networks** + VPN `utun*` separation + `Low Data` / `Hotspot` badge, `Apps & Tasks` flatRow column alignment (`196 px`), **Clear Checks** in Safe Restart Checklist, and enriched HTML/TXT/JSON report export
- [ ] GitHub Actions CI status (`amolvbharambe/ClearTask`): `v2.7.0` (`52691882569`), `v2.6.1` (`52600422839`), and `v2.6.0` docs (`52132303156`) all timed out after `~15m` awaiting GitHub-hosted `macos-15` arm64 runner capacity (`job was not acquired by Runner of type hosted`) — code/build itself did NOT fail; `v2.7.0` release is published as `Latest`
- [ ] Do NOT `git push` or run `gh release create` until confirmed by user

## Pre-Build Fixes Applied in `v2.8.0 (Build 18)`
- [x] Fixed compile error in `Sources/SystemMonitor.swift`: replaced accidentally pasted `RootCauseAssessment(...)` blocks inside `buildAdvisorFindings` with a proper `AdvisorFinding` for High Battery Power Draw (`>= 25 W`)
- [x] Removed unused dead helper `computeHealthVerdict()` from `Sources/SystemMonitor.swift`
- [x] Improved Menu Bar Live Power icon contrast (`.green` on AC / `.orange` on battery instead of `.yellow`) and added `HelpButton(topicID: "diag.live_power", size: 11)` in `Sources/MenuBarController.swift`
- [x] Migrated `build.sh` DMG creation to `diskutil image create from --format UDZO` (with `hdiutil create` fallback for macOS 13–15) and `ditto` staging

## Prior Feature Release (`v2.7.0 Build 17`)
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
