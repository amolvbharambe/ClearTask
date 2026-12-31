import AppKit
import SwiftUI

struct ChartsView: View {
    @ObservedObject var monitor: SystemMonitor
    @ObservedObject var settings: AppSettings
    @ObservedObject var networkState: NetworkStateMonitor
    let palette: ThemePalette
    @State private var selectedRange: HistoryRange = .live2m

    private var snap: SystemSnapshot { monitor.snapshot }
    private var points: [TimelinePoint] { monitor.timelinePoints(for: selectedRange) }

    private var rangeEmptyHint: String? {
        guard points.count < 2, selectedRange != .live2m, monitor.timelineLive2m.count >= 2 else {
            return nil
        }
        let sec = Int(selectedRange.bucketSeconds)
        let span = sec >= 60 ? "\(sec / 60) min" : "\(sec)s"
        return "Waiting for bucket #2 in \(selectedRange.rawValue) view (\(span) per point) — click 2 min to see live lines now."
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    SectionHeaderRow(
                        "Live Performance Charts",
                        subtitle: "Recording for \(DurationFormatter.format(monitor.recordingElapsedSeconds)) • \(points.count) \(points.count == 1 ? "sample" : "samples") in \(selectedRange.rawValue) view.",
                        helpKey: "nav.charts",
                        palette: palette
                    )
                    HStack(spacing: 8) {
                        Picker("Range", selection: $selectedRange) {
                            ForEach(HistoryRange.allCases) { r in
                                Text(r.rawValue).tag(r)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 240)
                        HelpButton(topicID: "charts.timeline", size: 13)

                        Button(settings.isPaused ? "Resume" : "Pause") {
                            settings.isPaused.toggle()
                            monitor.restartTimer()
                        }
                        .buttonStyle(.bordered)
                        HelpButton(topicID: "action.pause", size: 14)

                        Button("Clear History") {
                            monitor.clearHistory()
                        }
                        .buttonStyle(.bordered)
                        HelpButton(topicID: "action.clear_history", size: 14)
                    }
                }

                // Local Network Path Status Card (zero packet reading)
                ClearCard(palette: palette, padding: 12) {
                    HStack(spacing: 12) {
                        Image(systemName: networkState.state.isConnected ? "wifi" : "wifi.slash")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(networkState.state.isConnected ? (networkState.state.isConstrained || networkState.state.isExpensive ? .orange : .green) : .red)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text("Network State: \(networkState.state.statusLabel) (\(networkState.state.interfaceLabel))")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(palette.primaryText)
                                if networkState.state.isConstrained {
                                    Text("Low Data Mode")
                                        .font(.caption2)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1)
                                        .background(Color.orange.opacity(0.16))
                                        .foregroundColor(.orange)
                                        .cornerRadius(4)
                                }
                                if networkState.state.isExpensive {
                                    Text("Hotspot / Metered")
                                        .font(.caption2)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1)
                                        .background(Color.orange.opacity(0.16))
                                        .foregroundColor(.orange)
                                        .cornerRadius(4)
                                }
                                HelpButton(topicID: "charts.network_state", size: 12)
                            }
                            Text(networkState.state.plainExplanation)
                                .font(.caption)
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderRow(
                            "Processor Power (CPU %)",
                            subtitle: "Blue = your apps • Orange = macOS core tasks (0–100% across all \(snap.coreCount) cores)",
                            helpKey: "chart.cpu",
                            palette: palette
                        )
                        LiveLineChart(
                            series: [
                                SeriesData(name: "Your Apps", values: points.map { $0.cpuUser }, color: .blue),
                                SeriesData(name: "macOS Core", values: points.map { $0.cpuSystem }, color: .orange),
                                SeriesData(name: "Total", values: points.map { $0.cpuTotal }, color: .green)
                            ],
                            maxValue: 100,
                            unitSuffix: "%",
                            lowPower: settings.lowPowerMode || settings.ecoModeEnabled,
                            palette: palette,
                            height: 165,
                            emptyHint: rangeEmptyHint
                        )
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            SectionHeaderRow(
                                "Active Memory & Pressure",
                                subtitle: "Swap used: \(ByteFormatter.formatBytes(snap.swapUsedBytes, mode: settings.memoryUnitMode))",
                                helpKey: "chart.memory",
                                palette: palette
                            )
                            StatusBadge(
                                level: snap.memoryPressure,
                                customText: "Pressure: \(snap.memoryPressure == .calm ? "Green" : (snap.memoryPressure == .busy ? "Yellow" : "Red"))"
                            )
                        }
                        MemoryBreakdownBar(
                            active: snap.memoryActiveBytes,
                            wired: snap.memoryWiredBytes,
                            compressed: snap.memoryCompressedBytes,
                            total: snap.memoryTotalBytes,
                            unitMode: settings.memoryUnitMode,
                            palette: palette
                        )
                        LiveLineChart(
                            series: [
                                SeriesData(name: "Memory Used", values: points.map { $0.memoryUsedPercent }, color: .purple)
                            ],
                            maxValue: 100,
                            unitSuffix: "%",
                            lowPower: settings.lowPowerMode || settings.ecoModeEnabled,
                            palette: palette,
                            height: 125,
                            emptyHint: rangeEmptyHint
                        )
                    }
                }

                // Live Hardware Power Chart (supports 1s AppleSMC PSTR, optional IOReport Live Chip, or standard AppleSmartBattery SMC)
                let powerMode = settings.livePowerSourceMode
                let showingSMC = snap.livePower.isShowingLiveSMC(mode: powerMode)
                let showingChip = snap.livePower.isShowingLiveChip(mode: powerMode)
                let showingGPUOnly = snap.livePower.isShowingLiveGPUOnly(mode: powerMode)
                let chartWatts = snap.livePower.displayPrimaryWatts(mode: powerMode)
                let powerValues = points.compactMap { $0.systemPowerWatts }
                if !powerValues.isEmpty || chartWatts != nil || powerMode != .standard {
                    let pwrFresh = TelemetryMath.powerFreshnessLabel(lastUpdatedAt: snap.livePower.lastUpdatedAt, now: snap.timestamp, isOnACPower: snap.livePower.isExternalConnected)
                    let powerSubtitle: String = {
                        if showingSMC {
                            let dcNote = snap.livePower.smcPower?.dcInWatts.map { String(format: " • DC-In: %.1f W", $0) } ?? ""
                            let ratedNote = snap.livePower.adapterRatedWatts.flatMap { snap.livePower.isExternalConnected ? " • \($0) W adapter" : nil } ?? ""
                            return "AppleSMC PSTR (live 1s)\(dcNote)\(ratedNote) — zero sudo."
                        }
                        if showingChip {
                            let sysNote = snap.livePower.systemLoadWatts.map { String(format: " • Whole-Mac Sys Load: %.1f W (60s SMC)", $0) } ?? ""
                            return "\(snap.livePower.chipPowerStatusNote)\(sysNote)"
                        }
                        let gpuNote = showingGPUOnly ? (snap.livePower.chipPower.map { String(format: " • Live GPU: %.2f W (1–2s)", $0.gpuWatts) } ?? "") : ""
                        return "\(snap.livePower.sourceLabel)\(snap.livePower.adapterRatedWatts.map { " • \($0) W adapter" } ?? "")\(gpuNote)\(pwrFresh.isEmpty ? "" : " • \(pwrFresh)")"
                    }()
                    ClearCard(palette: palette) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) {
                                SectionHeaderRow(
                                    showingSMC ? "Live System Power (Watts • 1s)" : (showingChip ? "Live Chip Power (Watts • 1–2s)" : "Live Power Consumption (Watts)"),
                                    subtitle: powerSubtitle,
                                    helpKey: "chart.power",
                                    palette: palette
                                )
                                Picker("", selection: $settings.livePowerSourceMode) {
                                    ForEach(LivePowerSourceMode.allCases) { mode in
                                        Text(mode.shortLabel).tag(mode)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .frame(width: 215)
                                .onChange(of: settings.livePowerSourceMode) { _ in
                                    monitor.resetChipPowerBaseline()
                                    monitor.refreshNow(forceFreshSensors: true)
                                }
                                if let w = chartWatts {
                                    Text(String(format: "%.1f W", w))
                                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                                        .foregroundColor(.orange)
                                }
                            }
                            if showingChip, let chip = snap.livePower.chipPower {
                                HStack(spacing: 14) {
                                    Text(String(format: "CPU: %.2f W", chip.cpuWatts)).font(.caption.monospaced()).foregroundColor(.blue)
                                    Text(String(format: "GPU: %.2f W", chip.gpuWatts)).font(.caption.monospaced()).foregroundColor(.purple)
                                    Text(String(format: "ANE: %.2f W", chip.aneWatts)).font(.caption.monospaced()).foregroundColor(.teal)
                                    if let dram = chip.dramWatts {
                                        Text(String(format: "DRAM: %.2f W", dram)).font(.caption.monospaced()).foregroundColor(palette.secondaryText)
                                    }
                                    Spacer()
                                }
                            } else if showingGPUOnly, let chip = snap.livePower.chipPower {
                                HStack(spacing: 12) {
                                    Text(String(format: "GPU (live 1–2s): %.2f W", chip.gpuWatts)).font(.caption.monospaced()).foregroundColor(.purple)
                                    Text(showingSMC ? "CPU / ANE / DRAM restricted by macOS — showing real 1s AppleSMC PSTR above" : "CPU / ANE / DRAM: restricted to 0 by macOS (M4+ rootless) — showing real whole-Mac System Load above")
                                        .font(.caption2)
                                        .foregroundColor(palette.secondaryText)
                                    Spacer()
                                }
                            } else if powerMode != .standard && !showingSMC && !snap.livePower.chipPowerStatusNote.isEmpty {
                                Text(snap.livePower.chipPowerStatusNote)
                                    .font(.caption2)
                                    .foregroundColor(palette.secondaryText)
                            }
                            LiveLineChart(
                                series: [
                                    SeriesData(name: showingSMC ? "System Power (PSTR)" : (showingChip ? "Chip (CPU+GPU+ANE)" : "System Load"), values: powerValues, color: .orange)
                                ],
                                maxValue: nil,
                                unitSuffix: " W",
                                lowPower: settings.lowPowerMode || settings.ecoModeEnabled,
                                palette: palette,
                                height: 120,
                                emptyHint: rangeEmptyHint
                            )
                        }
                    }
                }

                // Separate Disk Section + Multiple Mounted Disks
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SectionHeaderRow(
                                "Disk Read / Write Speed",
                                subtitle: "Live kilobytes per second (KB/s) across readable apps • \(monitor.mountedVolumes.count) disk(s) mounted",
                                helpKey: "chart.disk",
                                palette: palette
                            )
                            Button("Refresh Disks") {
                                monitor.refreshExternalDrives()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        LiveLineChart(
                            series: [
                                SeriesData(name: "Read", values: points.map { $0.diskReadKBps }, color: .teal),
                                SeriesData(name: "Write", values: points.map { $0.diskWriteKBps }, color: .pink)
                            ],
                            maxValue: nil,
                            unitSuffix: " KB/s",
                            lowPower: settings.lowPowerMode || settings.ecoModeEnabled,
                            palette: palette,
                            height: 135,
                            emptyHint: rangeEmptyHint
                        )
                        if !monitor.mountedVolumes.isEmpty {
                            Divider().opacity(0.45)
                            VStack(spacing: 6) {
                                ForEach(monitor.mountedVolumes) { vol in
                                    HStack(spacing: 10) {
                                        Image(systemName: vol.isInternal ? "internaldrive.fill" : "externaldrive.fill")
                                            .foregroundColor(vol.isVeryLow ? .red : (vol.isLow ? .orange : .teal))
                                        Text(vol.name)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(palette.primaryText)
                                        Text(vol.kindLabel)
                                            .font(.system(size: 10))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(palette.cardSubtle)
                                            .foregroundColor(palette.secondaryText)
                                            .cornerRadius(4)
                                        Spacer()
                                        Text("\(ByteFormatter.formatDiskGB(vol.freeBytes)) free of \(ByteFormatter.formatDiskGB(vol.totalBytes)) (\(String(format: "%.0f%%", vol.freePercent)))")
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundColor(vol.isLow ? .orange : palette.secondaryText)
                                        Button("Finder") {
                                            monitor.revealInFinder(path: vol.path, bundleURL: nil)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                    }
                                }
                            }
                        }
                    }
                }

                // Separate Internet & Multiple Networks Section
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderRow(
                            "Internet & Networks (Download / Upload)",
                            subtitle: "Physical network totals exclude VPN tunnels (utun*) to avoid double-counting • never reads traffic contents",
                            helpKey: "chart.net",
                            palette: palette
                        )
                        LiveLineChart(
                            series: [
                                SeriesData(name: "Download", values: points.map { $0.netInKBps }, color: .green),
                                SeriesData(name: "Upload", values: points.map { $0.netOutKBps }, color: .indigo)
                            ],
                            maxValue: nil,
                            unitSuffix: " KB/s",
                            lowPower: settings.lowPowerMode || settings.ecoModeEnabled,
                            palette: palette,
                            height: 135,
                            emptyHint: rangeEmptyHint
                        )
                        if !snap.networkInterfaces.isEmpty {
                            Divider().opacity(0.45)
                            VStack(spacing: 6) {
                                ForEach(snap.networkInterfaces) { item in
                                    let label = networkState.state.interfaceTypes[item.name] ?? item.label
                                    HStack(spacing: 10) {
                                        Image(systemName: item.isVirtualVPN ? "lock.shield.fill" : (label.contains("Wi-Fi") ? "wifi" : "cable.connector"))
                                            .foregroundColor(item.isVirtualVPN ? .purple : .green)
                                        Text("\(label) (\(item.name))")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(palette.primaryText)
                                        if item.isVirtualVPN {
                                            Text("VPN • Not added to total")
                                                .font(.system(size: 9, weight: .semibold))
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Color.purple.opacity(0.14))
                                                .foregroundColor(.purple)
                                                .cornerRadius(4)
                                        }
                                        Spacer()
                                        Text("↓ \(ByteFormatter.formatRate(item.inBytesPerSec))   ↑ \(ByteFormatter.formatRate(item.outBytesPerSec))")
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundColor(palette.secondaryText)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(palette.background)
    }
}

// MARK: - Read-Only Startup & Login Items View

struct StartupItemsView: View {
    @ObservedObject var monitor: SystemMonitor
    let palette: ThemePalette

    @State private var selectedScope: StartupItem.Scope? = nil
    @State private var query: String = ""

    private var filteredItems: [StartupItem] {
        var list = monitor.startupItems
        if let scope = selectedScope {
            list = list.filter { $0.scope == scope }
        }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            list = list.filter {
                $0.displayName.lowercased().contains(q) ||
                $0.label.lowercased().contains(q) ||
                $0.plainExplanation.lowercased().contains(q)
            }
        }
        return list
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ClearCard(palette: palette) {
                    HStack(alignment: .center, spacing: 14) {
                        Image(systemName: "bolt.badge.clock.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.accentColor)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text("Startup & Background Helpers (Read-Only)")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(palette.primaryText)
                                HelpButton(topicID: "startup.list", size: 14)
                            }
                            Text("ClearTask never deletes or edits startup files directly — inspect what is installed here, then use Apple's System Settings to turn anything off safely.")
                                .font(.callout)
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        HStack(spacing: 6) {
                            Button("Open Login Items Settings") {
                                monitor.openLoginItemsSettings()
                            }
                            .buttonStyle(.borderedProminent)
                            HelpButton(topicID: "startup.open_settings", size: 14)
                        }
                    }
                }

                HStack(spacing: 10) {
                    TextField("Search startup helper...", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 280)

                    Button("All (\(monitor.startupItems.count))") { selectedScope = nil }
                        .buttonStyle(.bordered)
                        .tint(selectedScope == nil ? .accentColor : .secondary)

                    ForEach(StartupItem.Scope.allCases) { scope in
                        let count = monitor.startupItems.filter { $0.scope == scope }.count
                        Button("\(scope.rawValue) (\(count))") { selectedScope = scope }
                            .buttonStyle(.bordered)
                            .tint(selectedScope == scope ? .accentColor : .secondary)
                    }

                    Spacer()

                    Button("Rescan") {
                        monitor.refreshStartupItems()
                    }
                    .buttonStyle(.bordered)
                }

                if filteredItems.isEmpty {
                    ClearCard(palette: palette) {
                        Text("No LaunchAgent or LaunchDaemon .plist files matched your filter.")
                            .font(.callout)
                            .foregroundColor(palette.secondaryText)
                    }
                } else {
                    ForEach(filteredItems) { item in
                        ClearCard(palette: palette, padding: 12) {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: item.scope == .systemDaemon ? "lock.shield.fill" : "gearshape.2.fill")
                                    .font(.system(size: 16))
                                    .foregroundColor(item.scope == .systemDaemon ? .orange : .accentColor)
                                    .padding(.top, 2)

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 8) {
                                        Text(item.displayName)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundColor(palette.primaryText)
                                        Text(item.scope.rawValue)
                                            .font(.caption2)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(palette.cardSubtle)
                                            .cornerRadius(5)
                                        if item.runAtLoad {
                                            Text("Runs at Sign-In")
                                                .font(.caption2)
                                                .foregroundColor(.blue)
                                        }
                                        if item.keepAlive {
                                            Text("Stays Running")
                                                .font(.caption2)
                                                .foregroundColor(.orange)
                                        }
                                        if item.isDisabledFlag {
                                            Text("Disabled flag")
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                    Text(item.plainExplanation)
                                        .font(.caption)
                                        .foregroundColor(palette.secondaryText)
                                    Text(item.label)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(palette.secondaryText.opacity(0.85))
                                }

                                Spacer()

                                Button("Show in Finder") {
                                    monitor.revealInFinder(path: item.path, bundleURL: nil)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(palette.background)
    }
}

// MARK: - Alerts & Custom Notification Picker View

struct AlertsView: View {
    @ObservedObject var monitor: SystemMonitor
    @ObservedObject var settings: AppSettings
    @ObservedObject var alertManager: AlertManager
    let palette: ThemePalette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            SectionHeaderRow(
                                "Notification Permission Status",
                                subtitle: "Current status: \(alertManager.permissionLabel)",
                                helpKey: "alerts.test",
                                palette: palette
                            )
                            Button("Allow Notifications") {
                                alertManager.requestPermission()
                            }
                            .buttonStyle(.bordered)
                            Button("Open System Settings") {
                                monitor.openNotificationSettings()
                            }
                            .buttonStyle(.bordered)
                            Button("Send Test Notification") {
                                alertManager.sendTestNotification()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        if !alertManager.statusNote.isEmpty {
                            Text(alertManager.statusNote)
                                .font(.caption)
                                .foregroundColor(.accentColor)
                        }
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Toggle("Enable High-Usage Alerts", isOn: $settings.alertsEnabled)
                                .font(.system(size: 14, weight: .semibold))
                                .onChange(of: settings.alertsEnabled) { enabled in
                                    if enabled { alertManager.requestPermission() }
                                }
                            HelpButton(topicID: "alerts.enable", size: 14)
                            Spacer()
                        }

                        Divider().opacity(0.6)

                        HStack(spacing: 24) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Processor Power limit: \(Int(settings.cpuAlertThreshold))%")
                                        .font(.callout)
                                        .foregroundColor(palette.primaryText)
                                    HelpButton(topicID: "alerts.thresholds", size: 13)
                                }
                                Slider(value: $settings.cpuAlertThreshold, in: 50...98, step: 1)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Active Memory limit: \(Int(settings.memoryAlertThreshold))%")
                                    .font(.callout)
                                    .foregroundColor(palette.primaryText)
                                Slider(value: $settings.memoryAlertThreshold, in: 60...98, step: 1)
                            }
                        }

                        HStack(spacing: 12) {
                            Text("Wait between repeat alerts:")
                                .font(.callout)
                                .foregroundColor(palette.primaryText)
                            Picker("", selection: $settings.alertCooldownMinutes) {
                                Text("5 minutes").tag(5)
                                Text("10 minutes").tag(10)
                                Text("15 minutes").tag(15)
                                Text("30 minutes").tag(30)
                            }
                            .labelsHidden()
                            .frame(width: 140)
                            HelpButton(topicID: "alerts.cooldown", size: 13)
                            Spacer()
                        }
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Toggle("Quiet Hours (mute popups while sleeping or focusing)", isOn: $settings.quietHoursEnabled)
                                .font(.system(size: 14, weight: .semibold))
                            HelpButton(topicID: "alerts.quiet_hours", size: 14)
                            Spacer()
                        }
                        HStack(spacing: 20) {
                            DatePicker("Start Time:", selection: $settings.quietStartDate, displayedComponents: .hourAndMinute)
                                .disabled(!settings.quietHoursEnabled)
                            DatePicker("End Time:", selection: $settings.quietEndDate, displayedComponents: .hourAndMinute)
                                .disabled(!settings.quietHoursEnabled)
                            Spacer()
                        }
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Toggle("Daily Health Check-In Reminder", isOn: $settings.dailyReminderEnabled)
                                .font(.system(size: 14, weight: .semibold))
                                .onChange(of: settings.dailyReminderEnabled) { enabled in
                                    alertManager.syncDailyReminder(enabled: enabled, date: settings.dailyReminderDate)
                                }
                            HelpButton(topicID: "alerts.daily_reminder", size: 14)
                            Spacer()
                        }
                        HStack(spacing: 14) {
                            DatePicker("Remind me every day at:", selection: $settings.dailyReminderDate, displayedComponents: .hourAndMinute)
                                .disabled(!settings.dailyReminderEnabled)
                                .onChange(of: settings.dailyReminderDate) { newDate in
                                    if settings.dailyReminderEnabled {
                                        alertManager.syncDailyReminder(enabled: true, date: newDate)
                                    }
                                }
                            Spacer()
                        }
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SectionHeaderRow(
                                "Recent Alerts Log",
                                subtitle: "Saved in memory even during Quiet Hours.",
                                helpKey: "nav.alerts",
                                palette: palette
                            )
                            Button("Clear History") {
                                alertManager.clearHistory()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(alertManager.recentAlerts.isEmpty)
                            HelpButton(topicID: "action.clear_history", size: 13)
                        }

                        if alertManager.recentAlerts.isEmpty {
                            Text("No alerts triggered yet — your Mac is calm!")
                                .font(.callout)
                                .foregroundColor(palette.secondaryText)
                        } else {
                            ForEach(alertManager.recentAlerts) { item in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: item.level.symbol)
                                        .foregroundColor(item.level.color)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text(item.title)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundColor(palette.primaryText)
                                            Spacer()
                                            Text(item.timestamp, style: .time)
                                                .font(.caption2)
                                                .foregroundColor(palette.secondaryText)
                                        }
                                        Text(item.message)
                                            .font(.caption)
                                            .foregroundColor(palette.secondaryText)
                                    }
                                }
                                if item.id != alertManager.recentAlerts.last?.id {
                                    Divider().opacity(0.5)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(palette.background)
        .onAppear {
            alertManager.refreshAuthorizationStatus()
        }
    }
}
