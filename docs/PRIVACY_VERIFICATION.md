# Independent Privacy Verification Guide

Use these steps to verify ClearTask's 100% offline, privacy-first design yourself — without taking our word for it.

## 1. Verify Zero Outbound Network Connections
While ClearTask is running, execute:
```bash
lsof -nP -i -a -p $(pgrep -x ClearTask | head -n1) || echo "0 open network sockets"
```
**Expected:** Prints `0 open network sockets` (zero TCP/UDP sockets open).

For deeper packet-level observation during testing, run ClearTask alongside **Little Snitch**, **LuLu** (open-source macOS firewall), or:
```bash
sudo tcpdump -i any -nn "port not 53"   # Optional observation while clicking every tab
```
Confirm zero packets originate from ClearTask.

## 2. Verify Zero Networking Code in Source
Search the entire `Sources/` tree:
```bash
grep -rnE "URLSession|NSURLConnection|CFStream|BSD socket|http://|https://" Sources/
```
**Expected:** Only static documentation/SwiftUI `Link` references (such as Apple preferences URLs and optional `repositoryURL` in `AppInfo.swift`) — zero HTTP/socket calls.

## 3. Verify Opt-In File Storage & Permissions
If you enable **Settings → Save 7-Day Trends Locally**:
```bash
ls -la "$HOME/Library/Application Support/ClearTask/trends_7d.json"
```
**Expected:** Owner-only permissions (`-rw-------` / `0600`).  
After clicking **Delete Saved History**, the file should be gone immediately.

## 4. Verify Diagnostic Report Privacy Redaction
1. Open **Diagnostics → Export Report**.
2. Keep **Hide username & home folder path** checked.
3. Inspect the live Preview for `HTML`, `TXT`, and `JSON` — confirm `/Users/[redacted]` and `[user]` appear instead of your account name.
4. Save locally and verify no HTML `<script>` tags render unescaped.

## 5. Verify Process Termination Safety Log
Open **Privacy & Trust Center → Action Safety Log** after attempting a `Quit Gently` or blocked action — verify exact timestamp, PID, action, and outcome (`Sent` / `Blocked` / `Denied (EPERM)`).

## 6. Verify Opt-In Start at Login (`SMAppService`) & Local Palette Presets
1. Check **System Settings → General → Login Items** — ClearTask only appears if you explicitly toggled **Settings → Start ClearTask at Login** ON (strictly OFF by default).
2. Inspect saved custom palette preferences locally (read-only):
   ```bash
   defaults read com.amolvbharambe.cleartask | grep -E "customPalette|savedPalettes"
   ```
   **Expected:** Hex color JSON strings only — zero personal data or remote URLs.
3. Duplicate candidate scanning inside **Diagnostics → Storage** runs strictly read-only streaming `SHA-256` (capped at 60 files) only when you click **Scan My Storage**, and never deletes or uploads any file.

## 7. Cross-Check Live Power, Disks & Network Interfaces (`v2.7.0+`)
- **Live Power (`W`):** Cross-check read-only hardware values via `ioreg -r -c AppleSmartBattery | grep -E '"(Voltage|InstantAmperage|PowerTelemetryData|AdapterDetails)"'` (zero `sudo`).
- **Multiple Disks:** Compare with `ls /Volumes` (ClearTask excludes `/System/Volumes/*` internal duplicates).
- **Multiple Networks:** Compare interface names with `netstat -ib` — ClearTask reads byte counters only and excludes VPN tunnels (`utun*`) from physical totals so bandwidth is never double-counted.
