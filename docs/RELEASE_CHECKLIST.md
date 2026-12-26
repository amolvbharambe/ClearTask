# Release Acceptance Checklist

Complete this checklist for each major ClearTask release before labeling it fully hardware-validated.

## Build, Audit & Automated Checks
- [ ] `bash Tests/run_tests.sh` exits `0` (`0 failed`, all `90+` tests passing)
- [ ] `build.sh` compiles separate `arm64` and `x86_64` `.app` + `.dmg` bundles cleanly
- [ ] `lipo -archs` confirms `arm64` slice and `x86_64` slice independently
- [ ] `SHA256SUMS_v*.txt` and `release_manifest_v*.json` generated and verified
- [ ] `releaseguard audit` reports `0 FAIL` on public source tree
- [ ] GitHub Actions CI run passes green on `main`

## Hardware & OS Runtime Matrix
- [ ] **Apple Silicon Mac (`arm64`)** — launch, Overview, Apps, Explain My Mac, Charts, Diagnostics, Menu Bar
- [ ] **Physical Intel Mac (`x86_64`)** — verify native runtime (compilation alone is not runtime verification!)
- [ ] **RAM configurations:** 4/8 GB Mac (verify pressure colors & Swap), 16 GB+, 32 GB+
- [ ] **macOS versions:** Ventura (`13`), Sonoma (`14`), Sequoia (`15`), latest macOS
- [ ] **Battery-powered MacBook** vs. **Desktop / AC-powered Mac**

## Edge-Case & Reliability Scenarios
- [ ] Almost-full drive (< 10 GB free) shows Heavy storage alert accurately
- [ ] Multiple external drives / SD cards / DMGs mounted & unplugged cleanly
- [ ] Wi-Fi ↔ Ethernet switching and VPN toggling without phantom GB/s spikes
- [ ] Repeated sleep/wake cycles & real overnight lid-close battery drain tracking
- [ ] Apps opening/closing rapidly & PID reuse guard (revalidation aborts if PID changes)
- [ ] Permission-denied (`root`/SIP) termination displays honest explanation & logs `Denied (EPERM)`
- [ ] Monitoring **Pause / Resume** repeatedly shows `Paused` pill cleanly (never fake `0%`)
- [ ] Launching with **Notifications denied** works gracefully without crashing
- [ ] Large home library folder hits 25,000-file cap and displays `Partial (cap reached)`
- [ ] **24–72 hour stability run:** verify ClearTask RSS memory stays flat and CPU overhead remains low at `1s`, `2s`, and `5s` refresh intervals
- [ ] Gatekeeper first-open behavior on a fresh Mac (`Right-click → Open`) and clean upgrade between version-stamped `.app` bundles
