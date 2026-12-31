import AppKit
import SwiftUI

struct OverviewView: View {
    @ObservedObject var monitor: SystemMonitor
    @ObservedObject var settings: AppSettings
    @ObservedObject var networkState: NetworkStateMonitor
    let palette: ThemePalette
    let onOpenTab: (SidebarTab) -> Void
    let onRequestQuit: (Int32, String, Bool, Bool) -> Void // pid, name, isProtected, isForce

    private var snap: SystemSnapshot { monitor.snapshot }

    private var cpuLevel: HealthLevel {
        snap.totalCPUPercent >= 80 ? .heavy : (snap.totalCPUPercent >= 55 ? .busy : .calm)
    }

    private var topItems: [GroupedAppEntry] {
        let base = settings.hideSystemByDefault
            ? monitor.groupedApps.filter { $0.category != .system }
            : monitor.groupedApps
        return Array(base.prefix(5))
    }

    private var totalEnergyIndex: Double {
        monitor.groupedApps.reduce(0.0) { $0 + $1.totalEnergyScore }
    }

    private var energyLevel: HealthLevel {
        if totalEnergyIndex >= 140 { return .heavy }
        if totalEnergyIndex >= 65 { return .busy }
        return .calm
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Hero "Explain My Mac" 0–100 Health Score Banner
                ClearCard(palette: palette, padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .center, spacing: 16) {
                            // Score Ring
                            let report = monitor.healthScoreReport
                            ZStack {
                                Circle()
                                    .stroke(palette.cardSubtle, lineWidth: 6)
                                    .frame(width: 68, height: 68)
                                if !snap.isCalibrating {
                                    Circle()
                                        .trim(from: 0, to: CGFloat(report.overallScore) / 100.0)
                                        .stroke(snap.overallHealth.color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                                        .rotationEffect(.degrees(-90))
                                        .frame(width: 68, height: 68)
                                }
                                VStack(spacing: 0) {
                                    Text(snap.isCalibrating ? "—" : "\(report.overallScore)")
                                        .font(.system(size: 21, weight: .bold, design: .rounded))
                                        .foregroundColor(palette.primaryText)
                                    Text("/100")
                                        .font(.system(size: 9, weight: .medium))
                                        .foregroundColor(palette.secondaryText)
                                }
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(snap.isCalibrating ? "Health Score calibrating" : "Mac Health Score \(report.overallScore) out of 100, \(snap.overallHealth.rawValue)")

                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 8) {
                                    StatusBadge(level: snap.overallHealth, customText: snap.isCalibrating ? "Calibrating" : "Mac Health: \(snap.overallHealth.rawValue)")
                                    if !snap.isCalibrating, let delta = report.deltaFromPrevious, abs(delta) >= 2 {
                                        Text(delta > 0 ? "+\(delta) pts" : "\(delta) pts")
                                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                            .foregroundColor(delta > 0 ? .green : .orange)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background((delta > 0 ? Color.green : Color.orange).opacity(0.14))
                                            .cornerRadius(6)
                                    }
                                    if settings.isPaused {
                                        Text("PAUSED")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(.orange)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(Color.orange.opacity(0.16))
                                            .cornerRadius(6)
                                    }
                                    HelpButton(topicID: "explain.score", size: 15)
                                }
                                Text(snap.healthHeadline)
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(palette.primaryText)
                                Text(snap.healthDetail)
                                    .font(.callout)
                                    .foregroundColor(palette.secondaryText)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 8) {
                                Button {
                                    onOpenTab(.advisor)
                                } label: {
                                    Label("Explain My Mac", systemImage: "sparkles")
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .buttonStyle(.borderedProminent)

                                Button {
                                    onOpenTab(.apps)
                                } label: {
                                    Text("See All Apps")
                                        .font(.system(size: 12))
                                }
                                .buttonStyle(.bordered)
                            }
                        }

                        if !monitor.healthScoreReport.components.isEmpty {
                            HStack(spacing: 8) {
                                ForEach(monitor.healthScoreReport.components) { comp in
                                    let compColor: Color = comp.statusRank == 2 ? .red : (comp.statusRank == 1 ? .orange : .green)
                                    HStack(spacing: 5) {
                                        Circle().fill(compColor).frame(width: 6, height: 6)
                                        Text(comp.label)
                                            .font(.caption2)
                                            .foregroundColor(palette.secondaryText)
                                        Text("\(comp.score)")
                                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                                            .foregroundColor(palette.primaryText)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(palette.cardSubtle)
                                    .cornerRadius(7)
                                    .help("\(comp.label) (\(comp.weightPercent)% weight): \(comp.detail)")
                                }
                                Spacer()
                                if !snap.isCalibrating {
                                    HStack(spacing: 4) {
                                        Text("Confidence: \(monitor.healthScoreReport.dataConfidence)")
                                            .font(.caption2)
                                            .fontWeight(.semibold)
                                            .foregroundColor(monitor.healthScoreReport.dataConfidence == "High" ? .green : .orange)
                                        HelpButton(topicID: "explain.data_confidence", size: 11)
                                    }
                                    .help(monitor.healthScoreReport.confidenceNote)
                                }
                            }
                        }
                    }
                }

                // Active Before-and-After Verification Banner
                if let session = monitor.activeVerification, let eval = monitor.verificationEvaluation {
                    VerificationBannerCard(
                        session: session,
                        evaluation: eval,
                        palette: palette,
                        onDismiss: { monitor.dismissVerification() }
                    )
                }

                // Compact Worst Moment Today pill (when a notable dip occurred)
                if let worst = monitor.worstMoments.first {
                    ClearCard(palette: palette, padding: 11) {
                        HStack(spacing: 10) {
                            Image(systemName: "clock.badge.exclamationmark")
                                .foregroundColor(worst.score < 55 ? .red : .orange)
                            Text("Worst moment this session: \(worst.score)/100 (\(worst.verdict))")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Text(worst.timestamp, style: .time)
                                .font(.caption2)
                                .foregroundColor(palette.secondaryText)
                            if let app = worst.topAppName {
                                Text("• \(app)")
                                    .font(.caption)
                                    .foregroundColor(palette.secondaryText)
                            }
                            Spacer()
                            Button("View All") { onOpenTab(.advisor) }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            HelpButton(topicID: "insights.worst_moments", size: 12)
                        }
                    }
                }

                // Customizable Metric Cards Grid (lightweight 2-column VStack/HStack instead of LazyVGrid)
                let visibleCards = settings.dashboardLayout.visibleCardsInOrder
                VStack(spacing: 14) {
                    ForEach(Array(stride(from: 0, to: visibleCards.count, by: 2)), id: \.self) { rowStart in
                        HStack(alignment: .top, spacing: 14) {
                            dashboardMetricCard(visibleCards[rowStart])
                                .frame(maxWidth: .infinity)
                            if rowStart + 1 < visibleCards.count {
                                dashboardMetricCard(visibleCards[rowStart + 1])
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }

                // Secondary quick cards: Storage, Battery/Power, Temperature, Uptime
                if settings.dashboardLayout.showSecondaryStrip {
                HStack(spacing: 14) {
                    miniInfoCard(
                        title: "Free Storage",
                        value: ByteFormatter.formatDiskGB(snap.diskFreeBytes),
                        subtitle: "of \(ByteFormatter.formatDiskGB(snap.diskTotalBytes)) total",
                        icon: "internaldrive.fill",
                        level: snap.diskFreeBytes < 10_000_000_000 ? .heavy : (snap.diskFreeBytes < 20_000_000_000 ? .busy : .calm),
                        helpKey: "metric.storage"
                    )
                    miniInfoCard(
                        title: "Battery & Power",
                        value: snap.hasBattery ? "\(snap.batteryPercent)%" : "AC Power",
                        subtitle: snap.hasBattery ? (snap.isCharging ? "Charging" : (snap.isOnACPower ? "Plugged in" : "Running on battery")) : "No internal battery",
                        icon: snap.hasBattery ? (snap.isCharging ? "battery.100.bolt" : "battery.75") : "powerplug.fill",
                        level: (snap.hasBattery && !snap.isOnACPower && snap.batteryPercent < 20) ? .busy : .calm,
                        helpKey: "metric.battery"
                    )
                    miniInfoCard(
                        title: "Thermal State",
                        value: snap.thermalLabel,
                        subtitle: snap.thermalState == .nominal ? "macOS reports normal" : "May throttle briefly",
                        icon: "thermometer.medium",
                        level: snap.thermalLevel,
                        helpKey: "metric.thermal"
                    )
                    miniInfoCard(
                        title: "Time Since Restart",
                        value: DurationFormatter.format(snap.uptimeSeconds),
                        subtitle: String(format: "Load: %.2f", snap.loadAverage1m),
                        icon: "clock.fill",
                        level: snap.uptimeSeconds > 14 * 86400 ? .busy : .calm,
                        helpKey: "metric.uptime"
                    )
                }
                }

                // Live mini CPU sparkline
                if settings.dashboardLayout.showLiveChart {
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SectionHeaderRow(
                                "Live Processor Activity",
                                subtitle: "Blue = your apps • Orange = macOS core tasks",
                                helpKey: "chart.cpu",
                                palette: palette
                            )
                            Button("Open Full Charts") {
                                onOpenTab(.charts)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        LiveLineChart(
                            series: [
                                SeriesData(name: "Your Apps", values: monitor.history.map { $0.cpuUser }, color: .blue),
                                SeriesData(name: "macOS Core", values: monitor.history.map { $0.cpuSystem }, color: .orange)
                            ],
                            maxValue: 100,
                            unitSuffix: "%",
                            lowPower: settings.lowPowerMode || settings.ecoModeEnabled,
                            palette: palette,
                            height: 110
                        )
                    }
                }
                }

                // Top 5 Things Running Right Now
                if settings.dashboardLayout.showTopApps {
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SectionHeaderRow(
                                "Top Things Running Right Now",
                                subtitle: "Sorted by Active Memory. Expand or manage everything in Apps & Tasks.",
                                helpKey: "section.top_apps",
                                palette: palette
                            )
                            Button("View All") {
                                onOpenTab(.apps)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        if topItems.isEmpty {
                            Text("Reading running apps...")
                                .font(.callout)
                                .foregroundColor(palette.secondaryText)
                                .padding(.vertical, 8)
                        } else {
                            ForEach(topItems) { item in
                                HStack(spacing: 12) {
                                    AppIconThumbnail(bundleURL: item.bundleURL, category: item.category, size: 28)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(item.displayName)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundColor(palette.primaryText)
                                            if item.helperCount > 0 {
                                                Text("+\(item.helperCount) helpers")
                                                    .font(.caption2)
                                                    .foregroundColor(palette.secondaryText)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 1)
                                                    .background(palette.cardSubtle)
                                                    .cornerRadius(4)
                                            }
                                            if item.isProtectedSystem {
                                                Label("Protected", systemImage: "lock.shield.fill")
                                                    .font(.caption2)
                                                    .foregroundColor(.orange)
                                            }
                                        }
                                        Text(item.plainExplanation)
                                            .font(.caption)
                                            .foregroundColor(palette.secondaryText)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(ByteFormatter.formatBytes(item.totalMemoryBytes, mode: settings.memoryUnitMode))
                                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                            .foregroundColor(palette.primaryText)
                                        Text(String(format: "CPU %.1f%%", item.totalCPUPercent))
                                            .font(.caption2)
                                            .foregroundColor(palette.secondaryText)
                                    }
                                    if item.isProtectedSystem {
                                        HelpButton(topicID: "action.protected_system", size: 15)
                                    } else {
                                        Button("Quit") {
                                            onRequestQuit(item.primaryPID, item.displayName, item.isProtectedSystem, false)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                    }
                                }
                                .padding(.vertical, 4)
                                if item.id != topItems.last?.id {
                                    Divider().opacity(0.5)
                                }
                            }
                        }
                    }
                }
                }

                HStack {
                    Spacer()
                    Button {
                        onOpenTab(.settings)
                    } label: {
                        Label("Customize Dashboard Layout", systemImage: "slider.horizontal.3")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    HelpButton(topicID: "setting.dashboard_custom", size: 12)
                }
            }
            .padding(20)
        }
        .background(palette.background)
    }

    @ViewBuilder
    private func dashboardMetricCard(_ cardID: DashboardCardID) -> some View {
        switch cardID {
        case .processor:
            MetricCard(
                title: "Processor Power",
                technicalSubtitle: "CPU (\(snap.coreCount) cores)",
                value: snap.isCalibrating ? "Calibrating" : String(format: "%.0f%%", snap.totalCPUPercent),
                detail: snap.totalCPUPercent < 35
                    ? "Calm — plenty of speed left for other tasks."
                    : (snap.totalCPUPercent < 75 ? "Working normally on active apps." : "Very busy — fans may spin up."),
                progress: snap.isCalibrating ? 0 : snap.totalCPUPercent / 100.0,
                level: snap.isCalibrating ? .calm : cpuLevel,
                icon: "cpu.fill",
                helpKey: "metric.cpu",
                showTechnical: settings.showTechnicalLabels,
                lowPower: settings.lowPowerMode || settings.ecoModeEnabled,
                palette: palette
            )
        case .memory:
            MetricCard(
                title: "Active Memory",
                technicalSubtitle: "RAM Pressure: \(snap.memoryPressure.rawValue)",
                value: "\(ByteFormatter.formatBytes(snap.memoryUsedBytes, mode: settings.memoryUnitMode)) / \(ByteFormatter.formatDiskGB(snap.memoryTotalBytes))",
                detail: "Pressure: \(snap.memoryPressure == .calm ? "Green (Healthy)" : (snap.memoryPressure == .busy ? "Yellow (Tight)" : "Red (Low)")) • Swap: \(ByteFormatter.formatBytes(snap.swapUsedBytes, mode: .auto))",
                progress: snap.memoryUsedPercent / 100.0,
                level: snap.memoryPressure,
                icon: "memorychip.fill",
                helpKey: "metric.memory",
                showTechnical: settings.showTechnicalLabels,
                lowPower: settings.lowPowerMode || settings.ecoModeEnabled,
                palette: palette
            )
        case .energy:
            let pwr = snap.livePower
            let mode = settings.livePowerSourceMode
            let showingSMC = pwr.isShowingLiveSMC(mode: mode)
            let showingChip = pwr.isShowingLiveChip(mode: mode)
            let showingGPUOnly = pwr.isShowingLiveGPUOnly(mode: mode)
            let displayWatts = pwr.displayPrimaryWatts(mode: mode)
            let wattsText: String = {
                if let w = displayWatts {
                    return String(format: "%.1f W", w)
                }
                return snap.isCalibrating ? "Calibrating" : (energyLevel == .calm ? "Low" : (energyLevel == .busy ? "Medium" : "High"))
            }()
            let ageShort = TelemetryMath.powerAgeShort(lastUpdatedAt: pwr.lastUpdatedAt, now: snap.timestamp)
            let pwrDetail: String = {
                var parts: [String] = []
                if showingSMC {
                    parts.append("PSTR (Live 1s)")
                    if let dc = pwr.smcPower?.dcInWatts, dc > 0.01 {
                        parts.append(String(format: "DC-In %.1f W", dc))
                    }
                    if let rated = pwr.adapterRatedWatts, pwr.isExternalConnected {
                        parts.append("\(rated) W adapter")
                    } else if snap.hasBattery {
                        parts.append("\(snap.batteryPercent)% \(snap.isOnACPower ? "AC" : "battery")")
                    }
                    if showingGPUOnly, let gpuW = pwr.chipPower?.gpuWatts {
                        parts.append(String(format: "GPU %.2f W", gpuW))
                    }
                } else if showingChip, let chip = pwr.chipPower {
                    parts.append(String(format: "CPU %.1f • GPU %.1f • ANE %.1f W", chip.cpuWatts, chip.gpuWatts, chip.aneWatts))
                    if let sys = pwr.systemLoadWatts, sys > 0 {
                        parts.append(String(format: "Sys %.0fW", sys))
                    }
                    parts.append("Live 1–2s")
                } else {
                    if let load = pwr.systemLoadWatts, load > 0 {
                        parts.append("System Load")
                    } else if let bw = pwr.batteryWatts, abs(bw) > 0.05 {
                        parts.append(bw > 0 ? String(format: "Charging +%.1f W", bw) : String(format: "Discharging %.1f W", bw))
                    }
                    if let rated = pwr.adapterRatedWatts, pwr.isExternalConnected {
                        parts.append("\(rated) W adapter")
                    } else if snap.hasBattery {
                        parts.append("\(snap.batteryPercent)% \(snap.isOnACPower ? "AC" : "battery")")
                    }
                    if showingGPUOnly, let gpuW = pwr.chipPower?.gpuWatts {
                        parts.append(String(format: "Live GPU %.2f W", gpuW))
                    }
                    if !ageShort.isEmpty {
                        parts.append(pwr.isExternalConnected ? "SMC \(ageShort) (~60s)" : "SMC \(ageShort)")
                    }
                    if !showingGPUOnly {
                        let estText = energyLevel == .calm ? "Low" : (energyLevel == .busy ? "Med" : "High")
                        parts.append("App est.: \(estText)")
                    }
                }
                return parts.joined(separator: " • ")
            }()
            let pwrProgress: Double = {
                if let w = displayWatts {
                    let maxScale = showingChip ? 60.0 : Double(max(60, pwr.adapterRatedWatts ?? 90))
                    return min(1.0, w / maxScale)
                }
                return min(1.0, totalEnergyIndex / 180.0)
            }()
            let techSub: String = {
                if showingSMC {
                    return "AppleSMC PSTR • live 1s"
                }
                if showingChip {
                    return pwr.chipPowerStatusNote.isEmpty ? "Live Chip (IOReport)" : pwr.chipPowerStatusNote
                }
                if mode != .standard && !pwr.chipPowerStatusNote.isEmpty {
                    return pwr.chipPowerStatusNote
                }
                return ageShort.isEmpty ? pwr.sourceLabel : "\(pwr.sourceLabel) • \(ageShort)"
            }()
            MetricCard(
                title: showingSMC ? "Live System Power" : (showingChip ? "Live Chip Power" : (displayWatts != nil ? "Live Power" : "Power Drain (Estimate)")),
                technicalSubtitle: techSub,
                value: wattsText,
                detail: pwrDetail,
                progress: snap.isCalibrating ? 0 : pwrProgress,
                level: snap.isCalibrating ? .calm : energyLevel,
                icon: "bolt.heart.fill",
                helpKey: displayWatts != nil ? "diag.live_power" : "metric.energy",
                showTechnical: settings.showTechnicalLabels,
                lowPower: settings.lowPowerMode || settings.ecoModeEnabled,
                palette: palette
            )
        case .disk:
            overviewDiskCard
        case .network:
            overviewNetworkCard
        }
    }

    @ViewBuilder
    private var overviewDiskCard: some View {
        let volumes = monitor.mountedVolumes
        let diskLevel: HealthLevel = snap.diskTotalBytesPerSec > 80_000_000 ? .busy : (snap.diskFreeBytes < 10_000_000_000 ? .heavy : .calm)
        ClearCard(palette: palette, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "internaldrive.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(diskLevel.color)
                    Text("Disk & Drives")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(palette.secondaryText)
                    if volumes.count > 1 {
                        Text("\(volumes.count) disks")
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(palette.accent.opacity(0.14))
                            .foregroundColor(palette.accent)
                            .cornerRadius(4)
                    }
                    Spacer()
                    HelpButton(topicID: "metric.disk", size: 12)
                }

                Text(snap.isCalibrating ? "Calibrating" : "R \(ByteFormatter.formatRate(snap.diskReadBytesPerSec)) • W \(ByteFormatter.formatRate(snap.diskWriteBytesPerSec))")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(palette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if volumes.isEmpty {
                    Text("Free on main disk: \(ByteFormatter.formatDiskGB(snap.diskFreeBytes)) of \(ByteFormatter.formatDiskGB(snap.diskTotalBytes))")
                        .font(.caption)
                        .foregroundColor(palette.secondaryText)
                } else {
                    VStack(spacing: 4) {
                        ForEach(volumes.prefix(3)) { vol in
                            HStack(spacing: 6) {
                                Text(vol.name)
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .foregroundColor(palette.primaryText)
                                    .lineLimit(1)
                                Text(vol.kindLabel)
                                    .font(.system(size: 9))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(palette.cardSubtle)
                                    .foregroundColor(palette.secondaryText)
                                    .cornerRadius(3)
                                Spacer()
                                Text("\(ByteFormatter.formatDiskGB(vol.freeBytes)) free / \(ByteFormatter.formatDiskGB(vol.totalBytes))")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(vol.isVeryLow ? .red : (vol.isLow ? .orange : palette.secondaryText))
                            }
                        }
                        if volumes.count > 3 {
                            HStack {
                                Spacer()
                                Button("+\(volumes.count - 3) more in Storage") {
                                    onOpenTab(.diagnostics)
                                }
                                .buttonStyle(.link)
                                .font(.caption2)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var overviewNetworkCard: some View {
        let ifaces = snap.networkInterfaces
        let physicalIfaces = ifaces.filter { !$0.isVirtualVPN }
        let vpnCount = ifaces.count - physicalIfaces.count
        let netColor: Color = networkState.state.isConnected ? .green : .red
        ClearCard(palette: palette, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: networkState.state.isConnected ? "network" : "wifi.slash")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(netColor)
                    Text("Internet & Networks")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(palette.secondaryText)
                    if ifaces.count > 1 {
                        Text("\(physicalIfaces.count) net\(vpnCount > 0 ? " + \(vpnCount) VPN" : "")")
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(palette.accent.opacity(0.14))
                            .foregroundColor(palette.accent)
                            .cornerRadius(4)
                    }
                    if networkState.state.isConstrained {
                        Text("Low Data")
                            .font(.system(size: 9, weight: .semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.orange.opacity(0.16))
                            .foregroundColor(.orange)
                            .cornerRadius(4)
                    }
                    if networkState.state.isExpensive {
                        Text("Hotspot")
                            .font(.system(size: 9, weight: .semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.orange.opacity(0.16))
                            .foregroundColor(.orange)
                            .cornerRadius(4)
                    }
                    Spacer()
                    HelpButton(topicID: "metric.network", size: 12)
                }

                Text(snap.isCalibrating ? "Calibrating" : "↓ \(ByteFormatter.formatRate(snap.netInBytesPerSec)) • ↑ \(ByteFormatter.formatRate(snap.netOutBytesPerSec))")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(palette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if ifaces.isEmpty {
                    Text("\(networkState.state.statusLabel) (\(networkState.state.interfaceLabel)) • No active traffic counters")
                        .font(.caption)
                        .foregroundColor(palette.secondaryText)
                } else {
                    VStack(spacing: 4) {
                        ForEach(ifaces.prefix(3)) { item in
                            let label = networkState.state.interfaceTypes[item.name] ?? item.label
                            HStack(spacing: 6) {
                                Text(settings.showTechnicalLabels ? "\(label) (\(item.name))" : label)
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .foregroundColor(palette.primaryText)
                                    .lineLimit(1)
                                if item.isVirtualVPN {
                                    Text("VPN")
                                        .font(.system(size: 9, weight: .semibold))
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(Color.purple.opacity(0.14))
                                        .foregroundColor(.purple)
                                        .cornerRadius(3)
                                }
                                Spacer()
                                Text("↓ \(ByteFormatter.formatRate(item.inBytesPerSec))  ↑ \(ByteFormatter.formatRate(item.outBytesPerSec))")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(palette.secondaryText)
                            }
                        }
                        if ifaces.count > 3 {
                            HStack {
                                Spacer()
                                Button("+\(ifaces.count - 3) more in Live Charts") {
                                    onOpenTab(.charts)
                                }
                                .buttonStyle(.link)
                                .font(.caption2)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func miniInfoCard(title: String, value: String, subtitle: String, icon: String, level: HealthLevel, helpKey: String) -> some View {
        ClearCard(palette: palette, padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(level.color)
                    Text(title)
                        .font(.caption)
                        .foregroundColor(palette.secondaryText)
                        .lineLimit(1)
                    Spacer()
                    HelpButton(topicID: helpKey, size: 12)
                }
                Text(value)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(palette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundColor(palette.secondaryText)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Apps & Tasks View

struct AppsProcessesView: View {
    @ObservedObject var monitor: SystemMonitor
    @ObservedObject var settings: AppSettings
    let palette: ThemePalette
    let onRequestQuit: (Int32, String, Bool, Bool) -> Void

    @State private var searchText: String = ""
    @State private var filter: ActivityFilter = .all
    @State private var sortField: ProcessSortField = .memory
    @State private var expandedGroups: Set<String> = []

    private var filteredGrouped: [GroupedAppEntry] {
        var list = monitor.groupedApps
        switch filter {
        case .all:
            if settings.hideSystemByDefault && searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                list = list.filter { $0.category != .system }
            }
        case .apps:
            list = list.filter { $0.category == .apps }
        case .background:
            list = list.filter { $0.category == .background }
        case .system:
            list = list.filter { $0.category == .system }
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            list = list.filter { g in
                g.displayName.lowercased().contains(q) ||
                g.plainExplanation.lowercased().contains(q) ||
                String(g.primaryPID).contains(q) ||
                g.processes.contains { $0.name.lowercased().contains(q) || String($0.pid).contains(q) }
            }
        }

        switch sortField {
        case .memory: return list.sorted { $0.totalMemoryBytes > $1.totalMemoryBytes }
        case .cpu: return list.sorted { $0.totalCPUPercent > $1.totalCPUPercent }
        case .energy: return list.sorted { $0.totalEnergyScore > $1.totalEnergyScore }
        case .disk: return list.sorted { $0.totalDiskBytesPerSec > $1.totalDiskBytesPerSec }
        case .name: return list.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        }
    }

    private var filteredFlat: [ProcessEntry] {
        var list = monitor.processes
        switch filter {
        case .all:
            if settings.hideSystemByDefault && searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                list = list.filter { $0.category != .system }
            }
        case .apps:
            list = list.filter { $0.category == .apps }
        case .background:
            list = list.filter { $0.category == .background }
        case .system:
            list = list.filter { $0.category == .system }
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            list = list.filter { p in
                p.displayName.lowercased().contains(q) ||
                p.name.lowercased().contains(q) ||
                p.plainExplanation.lowercased().contains(q) ||
                String(p.pid).contains(q)
            }
        }

        switch sortField {
        case .memory: return list.sorted { $0.memoryBytes > $1.memoryBytes }
        case .cpu: return list.sorted { $0.cpuPercent > $1.cpuPercent }
        case .energy: return list.sorted { $0.energyScore > $1.energyScore }
        case .disk: return list.sorted { $0.totalDiskBytesPerSec > $1.totalDiskBytesPerSec }
        case .name: return list.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Controls Bar
            ClearCard(palette: palette, padding: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(palette.secondaryText)
                            TextField("Search app name, helper, or PID...", text: $searchText)
                                .textFieldStyle(.plain)
                            if !searchText.isEmpty {
                                Button { searchText = "" } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(palette.secondaryText)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(palette.cardSubtle)
                        .cornerRadius(8)
                        HelpButton(topicID: "control.search", size: 14)

                        Picker("Sort", selection: $sortField) {
                            ForEach(ProcessSortField.allCases) { f in
                                Text(f.rawValue).tag(f)
                            }
                        }
                        .frame(width: 180)
                        HelpButton(topicID: "control.sort", size: 14)
                    }

                    HStack(spacing: 14) {
                        HStack(spacing: 6) {
                            ForEach(ActivityFilter.allCases) { f in
                                Button {
                                    filter = f
                                } label: {
                                    Text(f.rawValue)
                                        .font(.system(size: 12, weight: filter == f ? .semibold : .regular))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(filter == f ? Color.accentColor.opacity(0.2) : palette.cardSubtle)
                                        .foregroundColor(filter == f ? .accentColor : palette.primaryText)
                                        .cornerRadius(8)
                                }
                                .buttonStyle(.plain)
                            }
                            HelpButton(topicID: "control.filter", size: 13)
                        }

                        Spacer()

                        HStack(spacing: 4) {
                            Toggle("Group Helpers", isOn: $settings.groupAppsByDefault)
                                .toggleStyle(.checkbox)
                                .font(.caption)
                            HelpButton(topicID: "control.group", size: 12)
                        }

                        HStack(spacing: 4) {
                            Toggle("Hide System", isOn: $settings.hideSystemByDefault)
                                .toggleStyle(.checkbox)
                                .font(.caption)
                            HelpButton(topicID: "control.hide_system", size: 12)
                        }

                        HStack(spacing: 4) {
                            Toggle("PIDs & Tech", isOn: $settings.showTechnicalLabels)
                                .toggleStyle(.checkbox)
                                .font(.caption)
                            HelpButton(topicID: "control.technical", size: 12)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            // Column Header
            HStack(spacing: 10) {
                Text(settings.groupAppsByDefault ? "\(filteredGrouped.count) items shown" : "\(filteredFlat.count) tasks shown")
                    .font(.caption)
                    .foregroundColor(palette.secondaryText)
                if monitor.snapshot.unreadableProcessCount > 0 {
                    HStack(spacing: 4) {
                        Text("• \(monitor.snapshot.unreadableProcessCount) restricted")
                            .font(.caption2)
                            .foregroundColor(palette.secondaryText)
                        HelpButton(topicID: "apps.restricted_count", size: 11)
                    }
                }
                Spacer()
                Text("Active Memory")
                    .font(.caption2).foregroundColor(palette.secondaryText)
                    .frame(width: 82, alignment: .trailing)
                Text("CPU")
                    .font(.caption2).foregroundColor(palette.secondaryText)
                    .frame(width: 60, alignment: .trailing)
                Text("Power")
                    .font(.caption2).foregroundColor(palette.secondaryText)
                    .frame(width: 58, alignment: .trailing)
                Text("Disk")
                    .font(.caption2).foregroundColor(palette.secondaryText)
                    .frame(width: 72, alignment: .trailing)
                Text("Actions")
                    .font(.caption2).foregroundColor(palette.secondaryText)
                    .frame(width: 196, alignment: .trailing)
            }
            .padding(.horizontal, 34)

            // Rows List
            ScrollView {
                LazyVStack(spacing: 8) {
                    if settings.groupAppsByDefault {
                        ForEach(filteredGrouped) { group in
                            groupedRow(group)
                        }
                    } else {
                        ForEach(filteredFlat) { proc in
                            flatRow(proc, indented: false)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .background(palette.background)
    }

    @ViewBuilder
    private func groupedRow(_ group: GroupedAppEntry) -> some View {
        let isExpanded = expandedGroups.contains(group.id)
        ClearCard(palette: palette, padding: 11) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    if group.helperCount > 0 {
                        Button {
                            if isExpanded { expandedGroups.remove(group.id) }
                            else { expandedGroups.insert(group.id) }
                        } label: {
                            Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(palette.secondaryText)
                                .frame(width: 14)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Spacer().frame(width: 14)
                    }

                    AppIconThumbnail(bundleURL: group.bundleURL, category: group.category, size: 28)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(group.displayName)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                                .lineLimit(1)
                            if group.helperCount > 0 {
                                Text("\(group.processes.count) tasks")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(palette.secondaryText)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(palette.cardSubtle)
                                    .cornerRadius(4)
                            }
                            if group.isProtectedSystem {
                                Text("System Protected")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(.orange)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Color.orange.opacity(0.14))
                                    .cornerRadius(4)
                            }
                            if monitor.appProfiles[group.id]?.isUnusualNow == true {
                                Text("Unusual")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(.purple)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Color.purple.opacity(0.16))
                                    .cornerRadius(4)
                            }
                            if settings.showTechnicalLabels {
                                Text("PID \(group.primaryPID) • \(group.totalThreads) thr\(group.isOwnedByRoot ? " • root" : "")")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(palette.secondaryText)
                            }
                        }
                        Text(group.plainExplanation)
                            .font(.caption)
                            .foregroundColor(palette.secondaryText)
                            .lineLimit(1)
                    }

                    Spacer()

                    Text(ByteFormatter.formatBytes(group.totalMemoryBytes, mode: settings.memoryUnitMode))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(palette.primaryText)
                        .frame(width: 82, alignment: .trailing)

                    Text(String(format: "%.1f%%", group.totalCPUPercent))
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(group.totalCPUPercent >= 50 ? .orange : palette.primaryText)
                        .frame(width: 60, alignment: .trailing)

                    Text(powerLabel(group.totalEnergyScore))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(powerColor(group.totalEnergyScore))
                        .frame(width: 58, alignment: .trailing)

                    Text(ByteFormatter.formatRate(group.totalDiskBytesPerSec))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(palette.secondaryText)
                        .frame(width: 72, alignment: .trailing)

                    HStack(spacing: 6) {
                        AppProfileButton(
                            profile: monitor.appProfiles[group.id],
                            appName: group.displayName,
                            unitMode: settings.memoryUnitMode
                        )

                        if group.isProtectedSystem {
                            HelpButton(topicID: "action.protected_system", size: 15)
                        } else {
                            Button("Quit") {
                                onRequestQuit(group.primaryPID, group.displayName, false, false)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .help("Quit Gently (lets app save open work)")
                            .accessibilityLabel("Quit \(group.displayName) gently")

                            Button("Force") {
                                onRequestQuit(group.primaryPID, group.displayName, false, true)
                            }
                            .buttonStyle(.bordered)
                            .tint(.red)
                            .controlSize(.small)
                            .help("Force Quit (stops immediately — unsaved work is lost)")
                            .accessibilityLabel("Force quit \(group.displayName)")
                        }

                        Menu {
                            if group.bundleURL != nil {
                                Button("Open / Bring to Front") {
                                    monitor.openApp(bundleURL: group.bundleURL, pid: group.primaryPID)
                                }
                            }
                            Button("Show in Finder") {
                                monitor.revealInFinder(path: group.executablePath, bundleURL: group.bundleURL)
                            }
                            Button("Copy Details") {
                                monitor.copyDetails(for: group, unitMode: settings.memoryUnitMode)
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.system(size: 14))
                                .foregroundColor(palette.secondaryText)
                        }
                        .menuStyle(.borderlessButton)
                        .frame(width: 24)
                    }
                    .frame(width: 196, alignment: .trailing)
                }

                if isExpanded && group.helperCount > 0 {
                    Divider().opacity(0.6)
                    VStack(spacing: 6) {
                        ForEach(group.processes) { proc in
                            flatRow(proc, indented: true)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func flatRow(_ proc: ProcessEntry, indented: Bool) -> some View {
        let content = HStack(spacing: 10) {
            if indented {
                Spacer().frame(width: 24)
            } else {
                AppIconThumbnail(bundleURL: proc.bundleURL, category: proc.category, size: 24)
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(indented ? proc.name : proc.displayName)
                        .font(.system(size: indented ? 12 : 13, weight: indented ? .medium : .semibold))
                        .foregroundColor(palette.primaryText)
                        .lineLimit(1)
                    if settings.showTechnicalLabels || indented {
                        Text("PID \(proc.pid)\(proc.isOwnedByRoot ? " • root" : "") • \(proc.threads) thr")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(palette.secondaryText)
                    }
                    if proc.isProtectedSystem {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.orange)
                    }
                }
                if !indented {
                    Text(proc.plainExplanation)
                        .font(.caption)
                        .foregroundColor(palette.secondaryText)
                        .lineLimit(1)
                }
            }

            Spacer()

            Text(ByteFormatter.formatBytes(proc.memoryBytes, mode: settings.memoryUnitMode))
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(palette.primaryText)
                .frame(width: 82, alignment: .trailing)

            Text(String(format: "%.1f%%", proc.cpuPercent))
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(proc.cpuPercent >= 50 ? .orange : palette.primaryText)
                .frame(width: 60, alignment: .trailing)

            Text(powerLabel(proc.energyScore))
                .font(.system(size: 11))
                .foregroundColor(powerColor(proc.energyScore))
                .frame(width: 58, alignment: .trailing)

            Text(ByteFormatter.formatRate(proc.totalDiskBytesPerSec))
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(palette.secondaryText)
                .frame(width: 72, alignment: .trailing)

            HStack(spacing: 6) {
                if proc.isProtectedSystem {
                    HelpButton(topicID: "action.protected_system", size: 14)
                } else {
                    Button("Quit") {
                        onRequestQuit(proc.pid, proc.displayName, false, false)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)

                    Button("Force") {
                        onRequestQuit(proc.pid, proc.displayName, false, true)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                    .controlSize(.mini)
                }
                Menu {
                    Button("Show in Finder") {
                        monitor.revealInFinder(path: proc.executablePath, bundleURL: proc.bundleURL)
                    }
                    Button("Copy Details") {
                        monitor.copyDetails(for: proc, unitMode: settings.memoryUnitMode)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundColor(palette.secondaryText)
                }
                .menuStyle(.borderlessButton)
                .frame(width: 24)
            }
            .frame(width: 196, alignment: .trailing)
        }

        if indented {
            content
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .background(palette.cardSubtle.opacity(0.6))
                .cornerRadius(7)
        } else {
            ClearCard(palette: palette, padding: 10) { content }
        }
    }

    private func powerLabel(_ score: Double) -> String {
        if score >= 50 { return "High" }
        if score >= 15 { return "Med" }
        return "Low"
    }

    private func powerColor(_ score: Double) -> Color {
        if score >= 50 { return .red }
        if score >= 15 { return .orange }
        return palette.secondaryText
    }
}

// MARK: - App Behavior Profile Popover & Verification Banner

struct AppProfileButton: View {
    let profile: AppBehaviorProfile?
    let appName: String
    let unitMode: MemoryUnitMode
    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            Image(systemName: profile?.isUnusualNow == true ? "waveform.badge.exclamationmark" : "waveform")
                .font(.system(size: 13))
                .foregroundColor(profile?.isUnusualNow == true ? .purple : .secondary)
        }
        .buttonStyle(.plain)
        .help("App Behavior Profile for \(appName)")
        .accessibilityLabel("Show behavior profile for \(appName)")
        .popover(isPresented: $isPresented, arrowEdge: .trailing) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(appName) — Profile")
                        .font(.headline)
                    Spacer()
                    HelpButton(topicID: "apps.profile", size: 13)
                }
                Divider()
                if let p = profile {
                    statRow("Samples seen", "\(p.sampleCount)")
                    statRow("Avg / Peak CPU", String(format: "%.1f%% / %.1f%%", p.averageCPUPercent, p.peakCPUPercent))
                    statRow("Avg / Peak Disk", "\(ByteFormatter.formatRate(p.averageDiskBytesPerSec)) / \(ByteFormatter.formatRate(p.peakDiskBytesPerSec))")
                    statRow("Avg Memory", ByteFormatter.formatBytes(p.averageMemoryBytes, mode: unitMode))
                    statRow("Peak Memory", ByteFormatter.formatBytes(p.peakMemoryBytes, mode: unitMode))
                    statRow("Avg Wake-ups", String(format: "%.1f /sec", p.averageWakeupsPerSec))
                    statRow("Runtime", DurationFormatter.format(p.runtimeSeconds))
                    statRow("Helpers now", "\(p.latestHelperCount)")
                    statRow("Avg Energy (Est.)", String(format: "%.1f", p.averageEnergyScore))
                    if let reason = p.unusualReason, p.isUnusualNow {
                        Text(reason)
                            .font(.caption)
                            .foregroundColor(.purple)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.purple.opacity(0.12))
                            .cornerRadius(7)
                    } else if let calmNote = p.calmNotice {
                        Text(calmNote)
                            .font(.caption)
                            .foregroundColor(.green)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.green.opacity(0.12))
                            .cornerRadius(7)
                    } else {
                        Text("Behaving normally compared with its own recent history.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } else {
                    Text("Collecting profile readings for \(appName)... check back in a few seconds.")
                        .font(.callout)
                        .foregroundColor(.secondary)
                }
            }
            .padding(14)
            .frame(width: 280)
        }
    }

    @ViewBuilder
    private func statRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.caption).foregroundColor(.secondary)
            Spacer()
            Text(value).font(.system(size: 11, weight: .semibold, design: .monospaced))
        }
    }
}

struct VerificationBannerCard: View {
    let session: VerificationSnapshotData
    let evaluation: VerificationEvaluation
    let palette: ThemePalette
    let onDismiss: () -> Void

    private var accentColor: Color {
        switch evaluation.outcome {
        case .improved: return .green
        case .slightlyImproved: return .teal
        case .watching: return .blue
        case .noChange: return .orange
        }
    }

    var body: some View {
        ClearCard(palette: palette, padding: 13) {
            HStack(spacing: 12) {
                Image(systemName: evaluation.outcome == .improved ? "checkmark.seal.fill" : (evaluation.outcome == .watching ? "timer" : "info.circle.fill"))
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(accentColor)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("Before & After Check: \(evaluation.outcome.rawValue)")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(palette.primaryText)
                        if !evaluation.isComplete {
                            Text("\(evaluation.remainingSeconds)s left")
                                .font(.caption2)
                                .foregroundColor(accentColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(accentColor.opacity(0.14))
                                .cornerRadius(5)
                        }
                        HelpButton(topicID: "explain.verification", size: 12)
                    }
                    Text(evaluation.summary)
                        .font(.caption)
                        .foregroundColor(palette.secondaryText)
                }

                Spacer()

                Button("Dismiss") { onDismiss() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }
}

// MARK: - "Explain My Mac" Advisor View

struct AdvisorView: View {
    @ObservedObject var monitor: SystemMonitor
    let palette: ThemePalette
    let onOpenApps: () -> Void
    let onRequestQuit: (Int32, String, Bool, Bool) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header card
                ClearCard(palette: palette, padding: 18) {
                    HStack(spacing: 14) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundColor(.accentColor)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text("Explain My Mac")
                                    .font(.system(size: 21, weight: .bold))
                                    .foregroundColor(palette.primaryText)
                                HelpButton(topicID: "explain.score", size: 15)
                            }
                            Text(monitor.snapshot.isCalibrating
                                 ? "Collecting baseline readings..."
                                 : "Health Score: \(monitor.healthScoreReport.overallScore)/100 (\(monitor.healthScoreReport.verdictLabel)) — \(monitor.healthScoreReport.explanation)")
                                .font(.callout)
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        Button("Open Apps & Tasks") {
                            onOpenApps()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }

                // Active Before-and-After Verification card
                if let session = monitor.activeVerification, let eval = monitor.verificationEvaluation {
                    VerificationBannerCard(
                        session: session,
                        evaluation: eval,
                        palette: palette,
                        onDismiss: { monitor.dismissVerification() }
                    )
                }

                // "What's Changed?" Baseline Comparison Card
                let base = monitor.baselineComparison
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderRow(
                            "What's Changed?",
                            subtitle: base.hasBaseline ? "Compared against your earlier \(base.baselineSampleCount)-sample baseline" : "Building your baseline...",
                            helpKey: "explain.whats_changed",
                            palette: palette
                        )
                        Text(base.headline)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(palette.primaryText)

                        if base.hasBaseline {
                            HStack(spacing: 16) {
                                changePill(label: "Processor", before: String(format: "%.0f%%", base.baselineCPUPercent), now: String(format: "%.0f%%", base.currentCPUPercent), delta: String(format: "%+.0f pts", base.cpuDeltaPoints), isHigh: base.cpuDeltaPoints >= 20)
                                changePill(label: "Active Memory", before: String(format: "%.0f%%", base.baselineMemoryPercent), now: String(format: "%.0f%%", base.currentMemoryPercent), delta: String(format: "%+.0f pts", base.memoryDeltaPoints), isHigh: base.memoryDeltaPoints >= 10)
                                changePill(label: "Disk Speed", before: ByteFormatter.formatRate(base.baselineDiskKBps * 1024), now: ByteFormatter.formatRate(base.currentDiskKBps * 1024), delta: ByteFormatter.formatRate(abs(base.diskDeltaKBps) * 1024), isHigh: base.diskDeltaKBps > 20_000)
                                Spacer()
                            }
                        }
                        Text("\(base.explanation) \(base.recommendation)")
                            .font(.callout)
                            .foregroundColor(palette.secondaryText)
                    }
                }

                // Root Cause Assessments
                SectionHeaderRow(
                    "Root Cause Findings (with Confidence & Evidence)",
                    subtitle: "Ordered by urgency so you know what is temporary vs. what actually needs attention.",
                    helpKey: "explain.root_cause",
                    palette: palette
                )

                ForEach(monitor.rootCauses) { cause in
                    let level: HealthLevel = cause.severityRank == 2 ? .heavy : (cause.severityRank == 1 ? .busy : .calm)
                    ClearCard(palette: palette) {
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: level.symbol)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundColor(level.color)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Text(cause.title)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(palette.primaryText)
                                    StatusBadge(level: level)
                                    Text("\(cause.confidence) confidence")
                                        .font(.caption2)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(palette.cardSubtle)
                                        .cornerRadius(5)
                                    Text(cause.durationLabel)
                                        .font(.caption2)
                                        .foregroundColor(palette.secondaryText)
                                    Text(cause.observedAt, style: .time)
                                        .font(.caption2)
                                        .foregroundColor(palette.secondaryText.opacity(0.85))
                                    Spacer()
                                    HelpButton(topicID: cause.helpKey, size: 14)
                                }
                                if !cause.matchedSignals.isEmpty {
                                    HStack(spacing: 6) {
                                        ForEach(cause.matchedSignals, id: \.self) { sig in
                                            Text(sig)
                                                .font(.system(size: 10, weight: .semibold))
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(Color.accentColor.opacity(0.14))
                                                .foregroundColor(.accentColor)
                                                .cornerRadius(5)
                                        }
                                        Spacer()
                                    }
                                }
                                Text(cause.evidence)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(palette.secondaryText)
                                Text(cause.explanation)
                                    .font(.callout)
                                    .foregroundColor(palette.secondaryText)
                                HStack(alignment: .center, spacing: 10) {
                                    Image(systemName: "lightbulb.fill")
                                        .font(.caption)
                                        .foregroundColor(.accentColor)
                                    Text(cause.suggestion)
                                        .font(.callout)
                                        .foregroundColor(palette.primaryText)
                                    Spacer()
                                    if !cause.isProtected, let pid = cause.relatedPID, let name = cause.relatedAppName {
                                        Button("Quit Gently") {
                                            onRequestQuit(pid, name, false, false)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                    }
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(palette.cardSubtle)
                                .cornerRadius(8)
                            }
                        }
                    }
                }

                // Worst Moments Today
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow(
                            "Worst Moments This Session",
                            subtitle: "Top 5 lowest Health Score dips (grouped by 60-second windows).",
                            helpKey: "insights.worst_moments",
                            palette: palette
                        )
                        if monitor.worstMoments.isEmpty {
                            Text("No notable dips yet — your Mac has stayed calm this entire session!")
                                .font(.callout)
                                .foregroundColor(palette.secondaryText)
                        } else {
                            ForEach(monitor.worstMoments) { moment in
                                HStack(alignment: .top, spacing: 10) {
                                    Text("\(moment.score)")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundColor(moment.score < 55 ? .red : .orange)
                                        .frame(width: 34, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(moment.verdict)
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(palette.primaryText)
                                            if let app = moment.topAppName {
                                                Text("• \(app)")
                                                    .font(.caption)
                                                    .foregroundColor(palette.secondaryText)
                                            }
                                            Spacer()
                                            Text(moment.timestamp, style: .time)
                                                .font(.caption2)
                                                .foregroundColor(palette.secondaryText)
                                        }
                                        Text(String(format: "CPU %.0f%% • Pressure: %@ • Thermal: %@", moment.cpuPercent, moment.memoryPressureLabel, moment.thermalLabel))
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(palette.secondaryText)
                                    }
                                }
                                if moment.id != monitor.worstMoments.last?.id {
                                    Divider().opacity(0.45)
                                }
                            }
                        }
                    }
                }

                // Safe Restart Checklist & "Is an App Frozen?" Rescue Guide
                SafeRestartCard(
                    monitor: monitor,
                    palette: palette
                )

                // 6-Question Plain-English Summary
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow(
                            "6-Question Plain-English Check",
                            helpKey: "explain.score",
                            palette: palette
                        )
                        let top = monitor.rootCauses.first
                        qaRow("1. Is my Mac healthy?", monitor.snapshot.isCalibrating ? "Calibrating..." : "\(monitor.healthScoreReport.verdictLabel) (\(monitor.healthScoreReport.overallScore)/100)")
                        qaRow("2. Why is it slow?", top?.severityRank == 0 ? "No slowdown detected right now." : (top?.title ?? "Check findings above"))
                        qaRow("3. Which app is responsible?", top?.relatedAppName ?? "None right now")
                        qaRow("4. Is it serious?", top?.severityRank == 2 ? "High strain — act safely." : (top?.severityRank == 1 ? "Moderate — watch or close unused tabs." : "No — completely calm."))
                        qaRow("5. What should I do?", top?.suggestion ?? "Nothing needed.")
                        qaRow("6. Did my last action help?", monitor.verificationEvaluation?.summary ?? "Quit an app via ClearTask to start a 90s check.")
                    }
                }
            }
            .padding(20)
        }
        .background(palette.background)
    }

    @ViewBuilder
    private func changePill(label: String, before: String, now: String, delta: String, isHigh: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundColor(palette.secondaryText)
            Text("\(before) → \(now)")
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(palette.primaryText)
            Text(delta)
                .font(.caption2)
                .foregroundColor(isHigh ? .orange : .green)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(palette.cardSubtle)
        .cornerRadius(8)
    }

    @ViewBuilder
    private func qaRow(_ q: String, _ a: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(q)
                .font(.caption)
                .foregroundColor(palette.secondaryText)
                .frame(width: 210, alignment: .leading)
            Text(a)
                .font(.caption)
                .foregroundColor(palette.primaryText)
            Spacer()
        }
    }
}

struct SafeRestartCard: View {
    @ObservedObject var monitor: SystemMonitor
    let palette: ThemePalette
    @State private var checkedApps: Set<String> = []
    @State private var showFrozenTips = false

    private var openUserApps: [GroupedAppEntry] {
        monitor.groupedApps.filter {
            $0.category == .apps &&
            $0.isRegularGUIApp &&
            !$0.isProtectedSystem &&
            $0.displayName != AppInfo.appName
        }
    }

    var body: some View {
        ClearCard(palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionHeaderRow(
                        "Safe Restart Checklist & Frozen App Rescue",
                        subtitle: monitor.snapshot.uptimeSeconds > 14 * 86400
                            ? "Your Mac hasn't restarted in \(Int(monitor.snapshot.uptimeSeconds / 86400)) days — saving work and restarting can help."
                            : "Uptime: \(DurationFormatter.format(monitor.snapshot.uptimeSeconds)). ClearTask never forces a restart.",
                        helpKey: "explain.safe_restart",
                        palette: palette
                    )
                    Button(showFrozenTips ? "Hide Frozen Guide" : "Is an App Frozen?") {
                        showFrozenTips.toggle()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    if !checkedApps.isEmpty {
                        Button("Clear Checks") {
                            checkedApps.removeAll()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                if !openUserApps.isEmpty {
                    Text("Check off open apps once your work is saved:")
                        .font(.caption)
                        .foregroundColor(palette.secondaryText)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        ForEach(openUserApps.prefix(8)) { app in
                            let isChecked = checkedApps.contains(app.id)
                            Toggle(
                                app.displayName,
                                isOn: Binding(
                                    get: { isChecked },
                                    set: { val in
                                        if val { checkedApps.insert(app.id) }
                                        else { checkedApps.remove(app.id) }
                                    }
                                )
                            )
                            .toggleStyle(.checkbox)
                            .font(.caption)
                        }
                    }
                }

                Text("When ready, click the Apple menu () in the top-left corner → Restart... (never unplug or hold the power button unless completely unresponsive).")
                    .font(.caption)
                    .foregroundColor(palette.secondaryText)

                if showFrozenTips {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("If an app is frozen (spinning beachball):")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(palette.primaryText)
                        Text("1. Wait 60 seconds — big saves or exports often unfreeze on their own.")
                            .font(.caption).foregroundColor(palette.secondaryText)
                        Text("2. Try Quit Gently inside ClearTask → Apps & Tasks (lets the app save first).")
                            .font(.caption).foregroundColor(palette.secondaryText)
                        Text("3. Still frozen? Press Cmd + Option + Esc (Apple's Force Quit dialog) or use Force in ClearTask.")
                            .font(.caption).foregroundColor(.red)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(palette.cardSubtle)
                    .cornerRadius(8)
                }
            }
        }
    }
}
