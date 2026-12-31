import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum UserGuideBuilder {
    static func markdown() -> String {
        let changesBlock = AppInfo.recentChanges.map { "- \($0)" }.joined(separator: "\n")
        let shortcutsBlock = AppInfo.keyboardShortcuts.map { "- `\($0.shortcut)`: \($0.action)" }.joined(separator: "\n")
        let repoLine = AppInfo.repositoryURL.map { "\n- **Source & Releases:** \($0)" } ?? ""

        return """
        # \(AppInfo.appName) End-User Guide

        - **Installed Version:** \(AppInfo.versionDisplay)
        - **Architecture:** \(AppInfo.architectureName)
        - **Release Track:** \(AppInfo.releaseTrack)
        - **Release Date:** \(AppInfo.releaseDate)
        - **System Requirement:** \(AppInfo.minimumMacOS)
        - **Privacy:** 100% offline — zero cloud accounts, analytics, ads, or network requests\(repoLine)

        ---

        ## 1. What's New in \(AppInfo.versionDisplay)
        \(changesBlock)

        ---

        ## 2. How to Install & Upgrade
        1. **Check your Mac chip:** Apple menu → **About This Mac**.
           - Apple M1 / M2 / M3 / M4 → download the **`AppleSilicon` (`arm64`)** `.dmg`.
           - Older Intel Mac → download the **`Intel` (`x86_64`)** `.dmg`.
        2. **Install:** Double-click the `.dmg`, then drag `\(AppInfo.appName)_v\(AppInfo.version)_Build\(AppInfo.buildNumber)_macOS_\(AppInfo.shortArchTag).app` into your **Applications** folder (or keep it wherever you prefer).
        3. **First launch (ad-hoc signed build):** Local and open-source builds do not carry a paid Apple Developer ID. If macOS Gatekeeper warns on first open, **right-click the app → Open → Open**, or visit **System Settings → Privacy & Security → Open Anyway**.
        4. **Upgrading:** Quit the running older copy (`Cmd + Q`), move the older versioned `.app` inside `/Applications` to a timestamped Trash folder (or Trash), copy the newer stamped `.app` into `/Applications`, and launch it. Because the `.app` filename includes the version and build, macOS may ask once to re-allow **Notification permission** (and re-enable opt-in **Start at Login**) after upgrading.

        ---

        ## 3. How to Uninstall Cleanly
        1. Quit ClearTask (from **Menu Bar → Quit** or `Cmd + Q`).
        2. Drag the `\(AppInfo.appName)_v*.app` bundle from **Applications** to **Trash**.
        3. *(Optional)* Remove saved local preferences in Terminal:
           `defaults delete \(AppInfo.bundleIdentifier)`
        4. *(Optional)* If you opted in to Local 7-Day Trend Storage, delete `~/Library/Application Support/ClearTask/trends_7d.json` (or click **Delete Saved History** inside **Settings → Performance Controls** first).

        ---

        ## 4. Complete Feature Walkthrough
        - **Overview (`Cmd + 1`):** Shows the transparent `0–100` Mac Health Score (`Calm` / `Busy` / `Heavy`), 5 weighted sub-scores, Data Confidence badge, **5 customizable cards** (`Processor`, `Active Memory`, separate **`Disk & Drives`** with multiple disks, separate **`Internet & Networks`** with multiple interfaces, and **`Live Power`** in real measured Watts), Quick Info Strip, Live CPU Sparkline, Worst Moment pill, and Top 5 Apps.
        - **Apps & Tasks (`Cmd + 2`):** Searchable, filterable list (`All / Apps / Background / System`) with **Smart App Grouping** (merges browser tabs & helper processes), expandable PIDs, **Everyday vs. Technical Mode**, rolling **App Behavior Profiles**, **Quit Gently** first, red **Force Quit**, and **Protected System Process Guard**.
        - **Explain My Mac / Advisor (`Cmd + 3`):** Multi-signal Root Cause correlation (CPU, Disk I/O, Memory Pressure, Thermal State), `What's Changed?` baseline comparison, **90-second Before-and-After Verification** after quitting apps, **Worst Moments This Session**, and **Safe Restart Checklist & Frozen App Rescue**.
        - **Live Charts (`Cmd + 4`):** Multi-range rolling graphs (`2 min / 15 min / 1 hour / 24 hours`) for CPU, Memory Pressure + Swap, **Live Power (`W`)** (when exposed), separate **Disk Read/Write + all mounted disks**, and separate **Internet & Networks per-interface speeds** (`Wi-Fi`, `Ethernet`, `Hotspot`, plus VPN `utun*` listed separately to avoid double-counting) with `NWPathMonitor` status.
        - **Startup Items:** Read-only viewer for `LaunchAgents` and `LaunchDaemons` with plain-English explanations and a shortcut to **System Settings → General → Login Items**.
        - **Diagnostics & Reports (`Cmd + 5`):**
          - **6-Step Check:** Quick pass over CPU, Memory/Swap, Storage, Thermal, Startup, and Score.
          - **Battery:** Measured `AppleSmartBattery` health/cycles + **Sleep / Overnight Battery Drain Tracker**.
          - **Storage (Read-Only):** External Drives + on-demand home-folder sizing, **Scan Completeness & Timestamp**, **Largest Files Found**, **Old Downloads (30+ days)**, and **Duplicate File Candidates** (size pre-filter + streaming SHA-256, identification only — never deletes files).
          - **Export Report:** `HTML`, `TXT`, or `JSON` with live preview and default-ON username/home-path redaction.
          - **Compare:** Side-by-side diff of two saved ClearTask JSON reports.
        - **Alerts & Reminders:** Optional High-Usage Alerts (CPU/Memory thresholds + cooldown), **Quiet Hours** time picker, **Daily Check-In** local notification picker, and test button.
        - **Privacy & Trust Center:** Full breakdown of what ClearTask reads, never reads, stores locally, **Action Safety Log** (Quit / Force Quit / PID-revalidation blocks / `EPERM`), and copyable `lsof` offline proof command.
        - **Tips & Tricks:** Plain-English myth-busters + offline **"What Is This Process?"** quick lookup dictionary.
        - **Settings (`Cmd + ,`):**
          - **10 Quick-Select Themes** (including **AMOLED True Black `#000000`**), **8 Quick-Select Accent Swatches**, and a collapsible **Customize Full Color Palette** editor with contrast check & Reset Colors.
          - **Larger Text Mode** and **Customizable Overview Dashboard**.
          - **Performance Controls:** Refresh Speed (`Slow 5s / Normal 2s / Fast 1s`), Pause, Low-Power/Reduced-Motion, **Monitoring Mode** (`Eco Smart-Throttled` vs. `Classic Direct Polling`), **Live Power Source** (`Live System 1s • AppleSMC PSTR` default on Apple Silicon, `Live Chip 1–2s • IOReport`, or `System Load ~60s AC • Standard`), **Auto-Slow When Hidden / Battery < 20%**, **Menu Bar Only** launch, opt-in **Start at Login** (`SMAppService`), and optional **7-Day Local Trend Storage**.
        - **Menu Bar Mini-Monitor:** Live `CPU% • RAM%` readout with health dot and quick-verdict popover (lazily mounted in Eco mode).

        ---

        ## 5. Keyboard Shortcuts & App Menu
        \(shortcutsBlock)
        - `Cmd + ,`: Open Settings
        - `Shift + Cmd + ?`: Open this End-User Guide (`v\(AppInfo.version) Build \(AppInfo.buildNumber)`)
        - `Help` menu: Quick links to End-User Guide, Tips & Tricks, Recent Changes, Version History, Privacy & Trust Center, and About.

        ---

        ## 6. Troubleshooting & FAQ
        - **Why do some system processes show limited counters?** ClearTask runs as a standard non-admin user with zero `sudo` or Full Disk Access prompts. Root and SIP-protected services hide internal counters on macOS.
        - **What is the difference between Live SMC, Chip, and Standard Power?** **Live SMC (`AppleSMC PSTR/PDTR`)** reads real whole-Mac system and DC-in wattage every **1 second** with zero `sudo` (works on M4 Pro even when Apple restricts CPU `IOReport` channels). **Chip (`IOReport`)** reads `CPU + GPU + ANE` where macOS exposes them (falling back to `PSTR` + live `GPU` on M4+). **Standard (`AppleSmartBattery`)** uses strictly public APIs (~60s batch on AC). Switch anytime in **Settings**, **Live Charts → Power**, or **Diagnostics → Battery**.
        - **Why is `kernel_task` using lots of CPU?** macOS uses `kernel_task` to cool the chip down when warm. Never try to quit it — check vents and close heavy apps.
        - **Is high Active Memory bad?** Not automatically. Focus on **Memory Pressure** (`Green / Yellow / Red`) and **Swap** rather than raw GB alone.
        - **How do I prove ClearTask is 100% offline?** While ClearTask is open, run: `lsof -nP -i -a -p $(pgrep -x ClearTask | head -n1)` — empty output confirms zero open network sockets.
        - **How do I reset colors or settings safely?** Open **Settings (`Cmd + ,`)** → **Reset Custom Colors** or **Reset to Defaults**. Your Mac files and other apps are never touched.
        - **Need to verify downloads?** Compare the `.dmg` SHA-256 hash with `SHA256SUMS_v\(AppInfo.version)_Build\(AppInfo.buildNumber).txt`.
        """
    }
}

struct UserGuideView: View {
    let palette: ThemePalette
    let onOpenTab: (SidebarTab) -> Void
    @State private var statusMessage: String = ""
    @State private var statusIsError = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ClearCard(palette: palette, padding: 18) {
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: "book.closed.fill")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundColor(palette.accent)
                            .frame(width: 44, height: 44)
                            .background(palette.accent.opacity(0.14))
                            .cornerRadius(10)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text("\(AppInfo.appName) End-User Guide")
                                    .font(.system(size: 21, weight: .bold))
                                    .foregroundColor(palette.primaryText)
                                HelpButton(topicID: "nav.guide", size: 15)
                            }
                            Text("Matched to your live installed build: \(AppInfo.versionDisplay) • \(AppInfo.architectureName) • \(AppInfo.releaseTrack) track")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(palette.accent)
                            Text("Always updated with every release — covers install, upgrade, uninstall, every feature, shortcuts, and FAQ.")
                                .font(.caption)
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()

                        VStack(alignment: .trailing, spacing: 6) {
                            Button("Copy as Markdown") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(UserGuideBuilder.markdown(), forType: .string)
                                statusIsError = false
                                statusMessage = "Copied v\(AppInfo.version) (Build \(AppInfo.buildNumber)) guide to clipboard."
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            Button("Save Guide (.md)...") {
                                saveMarkdown()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }
                    if !statusMessage.isEmpty {
                        Text(statusMessage)
                            .font(.caption)
                            .foregroundColor(statusIsError ? .red : .green)
                            .padding(.top, 8)
                    }
                }

                guideCard(title: "1. What's New in \(AppInfo.versionDisplay)", icon: "sparkles") {
                    ForEach(AppInfo.recentChanges, id: \.self) { line in
                        bullet(line)
                    }
                }

                guideCard(title: "2. Install & Upgrade", icon: "square.and.arrow.down.fill") {
                    bullet("Check chip: Apple menu → About This Mac → download AppleSilicon (arm64) for M1–M4 Macs or Intel (x86_64) for older Macs.")
                    bullet("Drag \(AppInfo.appName)_v\(AppInfo.version)_Build\(AppInfo.buildNumber)_macOS_\(AppInfo.shortArchTag).app from the .dmg into Applications.")
                    bullet("First open on ad-hoc signed builds: right-click the app → Open → Open (or System Settings → Privacy & Security → Open Anyway).")
                    bullet("Upgrading: quit the old copy (Cmd + Q), move the older versioned .app in /Applications to Trash, copy the newer stamped .app into /Applications, and launch it. macOS may re-ask Notification permission once (and re-enable opt-in Start at Login) for renamed .app bundles.")
                }

                guideCard(title: "3. Uninstall Cleanly", icon: "trash") {
                    bullet("Quit ClearTask (Menu Bar → Quit or Cmd + Q) and move the .app bundle from Applications to Trash.")
                    bullet("Optional: reset saved preferences with: defaults delete \(AppInfo.bundleIdentifier)")
                    bullet("Optional: delete opt-in 7-day history in Settings → Performance Controls → Delete Saved History.")
                }

                guideCard(title: "4. Every Section & How to Use It", icon: "square.grid.2x2.fill") {
                    guideRow("Overview (Cmd + 1)", "0–100 Health Score, sub-scores, 5 customizable cards (CPU, Memory, separate Disk & Drives, separate Internet & Networks, Live Power W with SMC update age), mini chart, and Top 5 Apps.", tab: .overview)
                    guideRow("Apps & Tasks (Cmd + 2)", "Search, filter, Smart App Grouping, Everyday vs. Technical Mode, Behavior Profiles, Quit Gently, red Force Quit, and Protected Guard.", tab: .apps)
                    guideRow("Explain My Mac (Cmd + 3)", "Multi-signal Root Cause correlation, What's Changed baseline, 90s Before-and-After Verification, Worst Moments, and Safe Restart Checklist.", tab: .advisor)
                    guideRow("Live Charts (Cmd + 4)", "2m / 15m / 1h / 24h rolling graphs for CPU, Memory + Swap, Live Power (W), Disk I/O + all mounted disks, and Internet per-interface speeds (excl. VPN double-count).", tab: .charts)
                    guideRow("Startup Items", "Read-only LaunchAgents & LaunchDaemons list with plain-English explanations and link to System Settings → Login Items.", tab: .startup)
                    guideRow("Diagnostics (Cmd + 5)", "6-Step Check, Battery & Sleep Drain Tracker, read-only Storage Drill-Down (Largest Files, Old Downloads, SHA-256 Duplicates), Report Export (HTML/TXT/JSON), and Compare.", tab: .diagnostics)
                    guideRow("Alerts & Reminders", "High-Usage Alerts with thresholds/cooldown, Quiet Hours picker, Daily Check-In local notification picker, and test notification button.", tab: .alerts)
                    guideRow("Privacy & Trust", "Offline promise, what is read / never read, Action Safety Log, and copyable lsof command proving zero network sockets.", tab: .privacy)
                    guideRow("Tips & Tricks", "Plain-English Mac myth-busters plus offline \"What Is This Process?\" lookup dictionary.", tab: .tips)
                    guideRow("Settings (Cmd + ,)", "10 themes (incl. AMOLED #000000), 8 accents, Custom Palette + Saved .json presets, Eco/Classic Mode, Auto-Slow, Menu Bar Only, opt-in Start at Login, and Dashboard layout.", tab: .settings)
                    guideRow("About", "Live Version + Build, track attribution, architecture, macOS version, self-overhead readout, and Copy System Info.", tab: .about)
                }

                guideCard(title: "5. Keyboard Shortcuts & App Menu", icon: "command") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        ForEach(AppInfo.keyboardShortcuts, id: \.shortcut) { item in
                            HStack {
                                Text(item.shortcut)
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(palette.cardSubtle)
                                    .cornerRadius(5)
                                Text(item.action)
                                    .font(.caption)
                                    .foregroundColor(palette.secondaryText)
                                Spacer()
                            }
                        }
                    }
                    bullet("App Menu bar also gives direct access to ClearTask → Settings… (Cmd + ,) and Help → End-User Guide (Shift + Cmd + ?), Tips, Recent Changes, Version History, Privacy, and About.")
                }

                guideCard(title: "6. Troubleshooting & FAQ", icon: "questionmark.bubble.fill") {
                    bullet("Why do some system processes show limited counters? Normal for a standard non-admin app — root and SIP-protected processes restrict deep metrics on macOS.")
                    bullet("Live SMC vs. Chip vs. Standard Power: Live SMC (AppleSMC PSTR/PDTR) shows real 1s whole-Mac watts (recommended on Apple Silicon, incl. M4+); Chip (IOReport) shows CPU+GPU+ANE where exposed (falls back to PSTR + live GPU on M4+); Standard (AppleSmartBattery) uses strictly public APIs (~60s AC batch).")
                    bullet("High kernel_task CPU: macOS cooling mechanism — never quit it; improve airflow and close heavy apps.")
                    bullet("High Active Memory: Healthy if Memory Pressure stays Green and Swap stays low.")
                    bullet("Verify 100% offline: Run `lsof -nP -i -a -p $(pgrep -x ClearTask | head -n1)` in Terminal while ClearTask is open; empty output = zero internet sockets.")
                    bullet("Reset colors or preferences: Use Settings → Reset Custom Colors or Reset to Defaults — never touches your files.")
                }
            }
            .padding(20)
        }
        .background(palette.background)
    }

    @ViewBuilder
    private func guideCard<Content: View>(title: String, icon: String, @ViewBuilder content: @escaping () -> Content) -> some View {
        ClearCard(palette: palette) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Image(systemName: icon)
                        .foregroundColor(palette.accent)
                    Text(title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(palette.primaryText)
                }
                content()
            }
        }
    }

    @ViewBuilder
    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•").foregroundColor(palette.accent)
            Text(text)
                .font(.callout)
                .foregroundColor(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func guideRow(_ title: String, _ desc: String, tab: SidebarTab) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Button(title) {
                onOpenTab(tab)
            }
            .buttonStyle(.link)
            .font(.system(size: 12, weight: .semibold))
            .frame(width: 175, alignment: .leading)
            Text(desc)
                .font(.caption)
                .foregroundColor(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
    }

    private func saveMarkdown() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "ClearTask_End_User_Guide_v\(AppInfo.version)_Build\(AppInfo.buildNumber).md"
        panel.allowedContentTypes = [.plainText]
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try UserGuideBuilder.markdown().write(to: url, atomically: true, encoding: .utf8)
                statusIsError = false
                statusMessage = "Saved \(url.lastPathComponent)."
            } catch {
                statusIsError = true
                statusMessage = "Could not save guide: \(error.localizedDescription)"
            }
        }
    }
}
