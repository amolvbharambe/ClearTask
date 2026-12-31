import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum DiagnosticsSubTab: String, CaseIterable, Identifiable {
    case check = "6-Step Check"
    case battery = "Battery"
    case storage = "Storage"
    case export = "Export Report"
    case compare = "Compare"

    var id: String { rawValue }
}

struct DiagnosticsHubView: View {
    @ObservedObject var monitor: SystemMonitor
    @ObservedObject var settings: AppSettings
    let palette: ThemePalette

    @State private var subTab: DiagnosticsSubTab = .check
    @State private var steps: [DiagnosticCheckStep] = []
    @State private var batteryDetails = BatteryReader.readDetails()
    @State private var storageFolders: [StorageFolderSummary] = []
    @State private var storageDeepReport: StorageDeepReport? = nil
    @State private var isScanningStorage = false
    @State private var hasScannedStorage = false
    @State private var exportFormat: ReportExportFormat = .html
    @State private var redactPrivacy = true
    @State private var exportStatusMessage: String = ""
    @State private var exportStatusIsError = false
    @State private var reportA: ParsedReportSummary? = nil
    @State private var reportB: ParsedReportSummary? = nil
    @State private var reportAName: String = "No file chosen"
    @State private var reportBName: String = "No file chosen"
    @State private var compareError: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionHeaderRow(
                    "Diagnostics & Reports",
                    subtitle: "Read-only checks, hardware battery info, folder sizing, and privacy-safe report exports.",
                    helpKey: "nav.diagnostics",
                    palette: palette
                )
                Picker("", selection: $subTab) {
                    ForEach(DiagnosticsSubTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 470)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch subTab {
                    case .check:
                        sixStepSection
                    case .battery:
                        batterySection
                    case .storage:
                        storageSection
                    case .export:
                        exportSection
                    case .compare:
                        compareSection
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .background(palette.background)
        .onAppear {
            refreshSteps()
            batteryDetails = BatteryReader.readDetails()
        }
    }

    // MARK: - 1. Six-Step Check

    @ViewBuilder
    private var sixStepSection: some View {
        ClearCard(palette: palette) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Guided 6-Step Mac Performance Check")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(palette.primaryText)
                        HelpButton(topicID: "diag.six_step", size: 14)
                    }
                    Text("Checks Processor, Memory & Swap, Storage, Thermal State, Startup helpers, and overall Health Score in one calm pass.")
                        .font(.callout)
                        .foregroundColor(palette.secondaryText)
                }
                Spacer()
                Button("Run Full Check") {
                    refreshSteps()
                }
                .buttonStyle(.borderedProminent)
            }
        }

        ForEach(steps) { step in
            let level: HealthLevel = step.statusRank == 2 ? .heavy : (step.statusRank == 1 ? .busy : .calm)
            ClearCard(palette: palette, padding: 13) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: level.symbol)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(level.color)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            Text(step.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            StatusBadge(level: level)
                            Spacer()
                        }
                        Text(step.summary)
                            .font(.callout)
                            .foregroundColor(palette.primaryText)
                        Text(step.evidence)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(palette.secondaryText)
                        Text("Next step: \(step.advice)")
                            .font(.caption)
                            .foregroundColor(.accentColor)
                    }
                }
            }
        }
    }

    // MARK: - 2. Battery Intelligence

    @ViewBuilder
    private var batterySection: some View {
        ClearCard(palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionHeaderRow(
                        "Measured Battery Hardware Health",
                        subtitle: batteryDetails.note,
                        helpKey: "diag.battery",
                        palette: palette
                    )
                    Button("Refresh Battery Info") {
                        monitor.refreshNow(forceFreshSensors: true)
                        batteryDetails = BatteryReader.readDetails()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                if !batteryDetails.hasBattery {
                    HStack(spacing: 10) {
                        Image(systemName: "powerplug.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.green)
                        Text("Desktop / AC-powered Mac — no internal battery to track.")
                            .font(.callout)
                            .foregroundColor(palette.secondaryText)
                    }
                    .padding(.vertical, 6)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        batteryMiniTile("Charge (Measured)", "\(batteryDetails.chargePercent)%", batteryDetails.isCharging ? "Charging" : (batteryDetails.isOnACPower ? "Plugged in" : "On battery"))
                        batteryMiniTile("Condition", batteryDetails.healthLabel, batteryDetails.conditionPercent.map { "\($0)% of design capacity" } ?? "Limited by macOS")
                        batteryMiniTile("Cycle Count", batteryDetails.cycleCount.map { "\($0)" } ?? "Unavailable", "Measured via AppleSmartBattery")
                    }
                    if let d = batteryDetails.designCapacityMAh, let m = batteryDetails.maxCapacityMAh {
                        Text("Raw capacities (measured): Current max \(m) mAh vs. Design \(d) mAh.")
                            .font(.caption)
                            .foregroundColor(palette.secondaryText)
                    }
                }
            }
        }

        ClearCard(palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    SectionHeaderRow(
                        "Live Power Consumption (Measured)",
                        subtitle: "Live SMC reads AppleSMC PSTR/PDTR (real whole-Mac watts every 1s, zero sudo). Chip uses IOReport; Standard uses AppleSmartBattery (~60s AC).",
                        helpKey: "diag.live_power",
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
                }
                let pwr = (monitor.snapshot.livePower.isAvailable || monitor.snapshot.livePower.chipPower != nil || monitor.snapshot.livePower.smcPower != nil) ? monitor.snapshot.livePower : batteryDetails.livePower
                if settings.livePowerSourceMode != .standard, let smc = pwr.smcPower, smc.isAvailable {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        batteryMiniTile(
                            "System Power (Live PSTR)",
                            smc.systemTotalWatts.map { String(format: "%.2f W", $0) } ?? "—",
                            "AppleSMC • updates every 1s"
                        )
                        batteryMiniTile(
                            "DC-In Power (Live PDTR)",
                            smc.dcInWatts.map { String(format: "%.2f W", $0) } ?? "—",
                            pwr.isExternalConnected ? "AppleSMC adapter input • live 1s" : "Unplugged / battery"
                        )
                    }
                }
                if settings.livePowerSourceMode == .liveChip {
                    if let chip = pwr.chipPower {
                        if chip.isCPURestricted {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                batteryMiniTile("CPU Power", "Restricted", "Blocked by macOS (0 mJ)")
                                batteryMiniTile("GPU Power (Live)", chip.isGPUOnlyRestricted ? String(format: "%.2f W", chip.gpuWatts) : "—", chip.isGPUOnlyRestricted ? "IOReport nJ (live)" : "0 / restricted")
                                batteryMiniTile("ANE Power", "Restricted", "Blocked by macOS (0 mJ)")
                            }
                            Text("On M4 / newer macOS, Apple returns 0 for unprivileged CPU, ANE, and DRAM IOReport channels (no sudo). Showing real whole-Mac System Load below alongside live GPU watts.")
                                .font(.caption2)
                                .foregroundColor(palette.secondaryText)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                batteryMiniTile("CPU Power (Live)", String(format: "%.2f W", chip.cpuWatts), "IOReport Energy Model")
                                batteryMiniTile("GPU Power (Live)", String(format: "%.2f W", chip.gpuWatts), "IOReport Energy Model")
                                batteryMiniTile("ANE Power (Live)", String(format: "%.2f W", chip.aneWatts), String(format: "SoC Total: %.2f W", chip.totalSoCWatts))
                            }
                            if let dram = chip.dramWatts {
                                Text(String(format: "Memory Rail (DRAM): %.2f W • Updated every %.1fs (excludes screen, SSD, Wi-Fi & charger losses).", dram, chip.sampleIntervalSeconds))
                                    .font(.caption2)
                                    .foregroundColor(palette.secondaryText)
                            } else {
                                Text(String(format: "Updated every %.1fs via dynamic IOReport (chip compute only — excludes screen, SSD, Wi-Fi & charger losses).", chip.sampleIntervalSeconds))
                                    .font(.caption2)
                                    .foregroundColor(palette.secondaryText)
                            }
                        }
                    } else if !pwr.chipPowerStatusNote.isEmpty {
                        Text(pwr.chipPowerStatusNote)
                            .font(.caption)
                            .foregroundColor(palette.secondaryText)
                    }
                }
                if !pwr.isAvailable {
                    if pwr.chipPower == nil {
                        Text("Live wattage telemetry is not exposed by macOS on this Mac configuration.")
                            .font(.callout)
                            .foregroundColor(palette.secondaryText)
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        batteryMiniTile(
                            "System Draw",
                            pwr.systemLoadWatts.map { String(format: "%.1f W", $0) } ?? "—",
                            pwr.sourceLabel
                        )
                        batteryMiniTile(
                            "Adapter Input / Rated",
                            pwr.adapterInputWatts.map { String(format: "%.1f W", $0) } ?? (pwr.isExternalConnected ? "Connected" : "Unplugged"),
                            pwr.adapterRatedWatts.map { "\($0) W rated wall adapter" } ?? "Running on battery"
                        )
                        batteryMiniTile(
                            "Battery Flow",
                            pwr.batteryWatts.map { abs($0) < 0.05 ? "0.0 W (Idle)" : String(format: "%+.1f W", $0) } ?? "—",
                            pwr.timeRemainingMinutes.map { "~\($0 / 60)h \($0 % 60)m left" } ?? (pwr.isCharging ? "Charging" : (pwr.isExternalConnected ? "On wall power" : "Calculating..."))
                        )
                    }
                    HStack(spacing: 16) {
                        if let mv = pwr.voltageMilliVolts {
                            Text(String(format: "Pack Voltage: %.2f V", Double(mv) / 1000.0))
                                .font(.caption)
                                .foregroundColor(palette.secondaryText)
                        }
                        if let ma = pwr.amperageMilliAmps {
                            Text("Battery Current: \(ma) mA")
                                .font(.caption)
                                .foregroundColor(palette.secondaryText)
                        }
                        if let updated = pwr.lastUpdatedAt {
                            let fresh = TelemetryMath.powerFreshnessLabel(lastUpdatedAt: updated, now: monitor.snapshot.timestamp, isOnACPower: pwr.isExternalConnected)
                            Text("Last tick: \(updated.formatted(date: .omitted, time: .standard)) (\(fresh))")
                                .font(.caption)
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                    }
                }
            }
        }

        ClearCard(palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeaderRow(
                    "Top Apps by Power Drain (Estimate)",
                    subtitle: "Software estimate based on CPU activity and background wake-ups — NOT an exact watt-meter reading.",
                    helpKey: "metric.energy",
                    palette: palette
                )
                let topEnergy = Array(
                    monitor.groupedApps
                        .filter { !$0.isProtectedSystem }
                        .sorted { $0.totalEnergyScore > $1.totalEnergyScore }
                        .prefix(5)
                )
                if topEnergy.isEmpty {
                    Text("Collecting app readings...")
                        .font(.callout)
                        .foregroundColor(palette.secondaryText)
                } else {
                    ForEach(topEnergy) { item in
                        HStack(spacing: 10) {
                            AppIconThumbnail(bundleURL: item.bundleURL, category: item.category, size: 22)
                            Text(item.displayName)
                                .font(.callout)
                                .foregroundColor(palette.primaryText)
                            Spacer()
                            Text(String(format: "Est. Index %.1f", item.totalEnergyScore))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(item.totalEnergyScore >= 50 ? .orange : palette.secondaryText)
                        }
                        if item.id != topEnergy.last?.id {
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
        }

        ClearCard(palette: palette) {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeaderRow(
                    "Sleep / Overnight Battery Drain",
                    subtitle: "Measured battery % drop between macOS sleep and wake while ClearTask stays open.",
                    helpKey: "diag.sleep_drain",
                    palette: palette
                )
                if monitor.sleepEvents.isEmpty {
                    Text("No sleep/wake cycles recorded yet in this session. Leave ClearTask running when closing the lid to measure standby drain automatically.")
                        .font(.callout)
                        .foregroundColor(palette.secondaryText)
                } else {
                    ForEach(monitor.sleepEvents) { ev in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: ev.dropPercent >= 5 ? "moon.stars.fill" : "checkmark.circle.fill")
                                .foregroundColor(ev.dropPercent >= 5 ? .orange : .green)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(ev.startPercent)% → \(ev.wakePercent)% (−\(ev.dropPercent)%) over \(DurationFormatter.format(ev.durationSeconds))")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(palette.primaryText)
                                Text(ev.explanation)
                                    .font(.caption)
                                    .foregroundColor(palette.secondaryText)
                            }
                            Spacer()
                            Text(ev.wokeAt, style: .time)
                                .font(.caption2)
                                .foregroundColor(palette.secondaryText)
                        }
                        if ev.id != monitor.sleepEvents.last?.id {
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 5. Compare Two Saved Reports

    @ViewBuilder
    private var compareSection: some View {
        ClearCard(palette: palette) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeaderRow(
                    "Compare Two Saved ClearTask Reports (Before vs. After)",
                    subtitle: "Pick two JSON exports from Diagnostics → Export Report to see what improved or got worse.",
                    helpKey: "diag.compare",
                    palette: palette
                )

                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Earlier Report (A)").font(.caption).foregroundColor(palette.secondaryText)
                        Button("Choose JSON A...") { pickReportJSON(isFirst: true) }
                            .buttonStyle(.bordered)
                        Text(reportAName).font(.caption2).foregroundColor(palette.secondaryText).lineLimit(1)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Later Report (B)").font(.caption).foregroundColor(palette.secondaryText)
                        Button("Choose JSON B...") { pickReportJSON(isFirst: false) }
                            .buttonStyle(.bordered)
                        Text(reportBName).font(.caption2).foregroundColor(palette.secondaryText).lineLimit(1)
                    }
                    Spacer()
                }

                if !compareError.isEmpty {
                    Text(compareError).font(.caption).foregroundColor(.red)
                }
            }
        }

        if let a = reportA, let b = reportB {
            let diff = InsightsEngine.compareReports(earlier: a, later: b)
            let trendColor: Color = diff.overallTrend == "Improved" ? .green : (diff.overallTrend == "Worse" ? .red : .blue)
            ClearCard(palette: palette) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(diff.headline)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(trendColor)
                        Spacer()
                        Text(diff.overallTrend)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(trendColor.opacity(0.14))
                            .foregroundColor(trendColor)
                            .cornerRadius(999)
                    }
                    diffRow("Health Score", "\(a.healthScore)/100 (\(a.verdict))", "\(b.healthScore)/100 (\(b.verdict))", String(format: "%+d pts", diff.scoreDelta))
                    diffRow("Processor Power", String(format: "%.1f%%", a.cpuPercent), String(format: "%.1f%%", b.cpuPercent), String(format: "%+.1f pts", diff.cpuDelta))
                    diffRow("Active Memory", String(format: "%.0f%% (%@)", a.memoryUsedPercent, a.memoryPressure), String(format: "%.0f%% (%@)", b.memoryUsedPercent, b.memoryPressure), String(format: "%+.0f pts", diff.memoryDelta))
                    diffRow("Free Storage", String(format: "%.1f GB", a.diskFreeGB), String(format: "%.1f GB", b.diskFreeGB), String(format: "%+.1f GB", diff.diskFreeDeltaGB))
                    diffRow("Thermal State", a.thermalState, b.thermalState, a.thermalState == b.thermalState ? "Same" : "Changed")
                    Text("Report A: \(a.versionLabel) at \(a.generatedAt) • Report B: \(b.versionLabel) at \(b.generatedAt)")
                        .font(.caption2)
                        .foregroundColor(palette.secondaryText)
                }
            }
        }
    }

    @ViewBuilder
    private func diffRow(_ metric: String, _ before: String, _ after: String, _ delta: String) -> some View {
        HStack {
            Text(metric).font(.callout).foregroundColor(palette.secondaryText).frame(width: 140, alignment: .leading)
            Text(before).font(.system(size: 12, design: .monospaced)).foregroundColor(palette.primaryText).frame(width: 150, alignment: .leading)
            Text("→").foregroundColor(palette.secondaryText)
            Text(after).font(.system(size: 12, design: .monospaced)).foregroundColor(palette.primaryText).frame(width: 150, alignment: .leading)
            Spacer()
            Text(delta).font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundColor(.accentColor)
        }
    }

    private func pickReportJSON(isFirst: Bool) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            guard let data = try? Data(contentsOf: url),
                  let parsed = InsightsEngine.parseReportJSON(data: data) else {
                compareError = "Could not read \(url.lastPathComponent) — make sure it is a ClearTask JSON export."
                return
            }
            compareError = ""
            if isFirst {
                reportA = parsed
                reportAName = url.lastPathComponent
            } else {
                reportB = parsed
                reportBName = url.lastPathComponent
            }
        }
    }

    // MARK: - 3. Storage Intelligence (Read-Only)

    @ViewBuilder
    private var storageSection: some View {
        // All Mounted Disks & External Volumes (instant read-only check)
        ClearCard(palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionHeaderRow(
                        "Mounted Disks & External Drives",
                        subtitle: "Internal SSD(s), USB drives, SD cards, external SSDs & mounted DMGs — read-only, never auto-ejects.",
                        helpKey: "diag.external_drives",
                        palette: palette
                    )
                    Button("Refresh Drives") {
                        monitor.refreshExternalDrives()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                if monitor.mountedVolumes.isEmpty {
                    Text("No mounted volumes found right now.")
                        .font(.callout)
                        .foregroundColor(palette.secondaryText)
                } else {
                    ForEach(monitor.mountedVolumes) { drive in
                        HStack(spacing: 10) {
                            Image(systemName: drive.isInternal ? "internaldrive.fill" : "externaldrive.fill")
                                .foregroundColor(drive.isVeryLow ? .red : (drive.isLow ? .orange : .green))
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(drive.name)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(palette.primaryText)
                                    Text(drive.kindLabel)
                                        .font(.system(size: 10))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(palette.cardSubtle)
                                        .foregroundColor(palette.secondaryText)
                                        .cornerRadius(4)
                                }
                                Text("\(ByteFormatter.formatDiskGB(drive.freeBytes)) free of \(ByteFormatter.formatDiskGB(drive.totalBytes)) (\(String(format: "%.0f%%", drive.freePercent)) free)")
                                    .font(.caption)
                                    .foregroundColor(drive.isLow ? .orange : palette.secondaryText)
                            }
                            Spacer()
                            Button("Show in Finder") {
                                monitor.revealInFinder(path: drive.path, bundleURL: nil)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        if drive.id != monitor.mountedVolumes.last?.id {
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
        }

        ClearCard(palette: palette) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Storage Intelligence (Read-Only)")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(palette.primaryText)
                        HelpButton(topicID: "diag.storage", size: 14)
                    }
                    Text("Runs only when you click Scan My Storage — inspects readable home folders safely without deleting a single file or asking for Full Disk Access.")
                        .font(.callout)
                        .foregroundColor(palette.secondaryText)
                }
                Spacer()
                if isScanningStorage {
                    ProgressView().controlSize(.small)
                }
                Button(hasScannedStorage ? "Rescan Folders" : "Scan My Storage") {
                    runStorageScan()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isScanningStorage)
            }
        }

        if hasScannedStorage {
            if let deep = storageDeepReport {
                ClearCard(palette: palette, padding: 11) {
                    HStack(spacing: 10) {
                        Image(systemName: deep.wasPartiallyCapped ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                            .foregroundColor(deep.wasPartiallyCapped ? .orange : .green)
                        Text(
                            StorageInsights.scanCompletenessLabel(
                                wasFolderCapped: deep.wasFolderCapped,
                                wasDuplicateHashCapped: deep.wasDuplicateHashCapped,
                                duplicateFilesHashed: deep.duplicateFilesHashed
                            )
                        )
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(palette.primaryText)
                        Text("• \(deep.filesVisited) items inspected")
                            .font(.caption)
                            .foregroundColor(palette.secondaryText)
                        Spacer()
                        Text("Scanned at \(deep.scannedAt, style: .time)")
                            .font(.caption2)
                            .foregroundColor(palette.secondaryText)
                        HelpButton(topicID: "diag.storage_drilldown", size: 12)
                    }
                }
            }

            let maxBytes = max(1, storageFolders.first?.sizeBytes ?? 1)
            ForEach(storageFolders) { folder in
                ClearCard(palette: palette, padding: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 10) {
                            Image(systemName: folder.isCaution ? "folder.badge.questionmark" : "folder.fill")
                                .foregroundColor(folder.isCaution ? .orange : .accentColor)
                            Text(folder.displayName)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Text(folder.safetyLabel)
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background((folder.isCaution ? Color.orange : Color.green).opacity(0.14))
                                .foregroundColor(folder.isCaution ? .orange : .green)
                                .cornerRadius(5)
                            if folder.isPartial {
                                Text("Partial (cap reached)")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text(ByteFormatter.formatBytes(folder.sizeBytes, mode: settings.memoryUnitMode))
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(palette.primaryText)
                            Button("Show in Finder") {
                                monitor.revealInFinder(path: folder.path, bundleURL: nil)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(palette.cardSubtle)
                                Capsule()
                                    .fill(folder.isCaution ? Color.orange : Color.accentColor)
                                    .frame(width: max(4, geo.size.width * CGFloat(Double(folder.sizeBytes) / Double(maxBytes))))
                            }
                        }
                        .frame(height: 5)
                        Text(folder.plainExplanation)
                            .font(.caption)
                            .foregroundColor(palette.secondaryText)
                    }
                }
            }

            if let deep = storageDeepReport {
                // Largest Individual Files
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow(
                            "Largest Files Found (Read-Only)",
                            subtitle: "Top individual files >= 1 MB across Downloads, Desktop, Movies, Documents, App Logs, and Trash.",
                            helpKey: "diag.storage_drilldown",
                            palette: palette
                        )
                        if deep.largestFiles.isEmpty {
                            Text("No large files (>= 1 MB) found in scanned folders.")
                                .font(.callout)
                                .foregroundColor(palette.secondaryText)
                        } else {
                            ForEach(deep.largestFiles) { file in
                                HStack(spacing: 10) {
                                    Image(systemName: "doc.fill").foregroundColor(.accentColor)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(file.name).font(.system(size: 12, weight: .semibold)).foregroundColor(palette.primaryText).lineLimit(1)
                                        Text(file.folderGroup).font(.caption2).foregroundColor(palette.secondaryText)
                                    }
                                    Spacer()
                                    Text(ByteFormatter.formatBytes(file.sizeBytes, mode: settings.memoryUnitMode))
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(palette.primaryText)
                                    Button("Show in Finder") {
                                        monitor.revealInFinder(path: file.path, bundleURL: nil)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }
                                if file.id != deep.largestFiles.last?.id { Divider().opacity(0.4) }
                            }
                        }
                    }
                }

                // Old Downloads (30+ days)
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow(
                            "Old Downloads (30+ Days Untouched)",
                            subtitle: "Review old installers, zips, or videos inside ~/Downloads — nothing is deleted automatically.",
                            helpKey: "diag.storage_drilldown",
                            palette: palette
                        )
                        if deep.oldDownloads.isEmpty {
                            Text("Nice — no downloads older than 30 days found.")
                                .font(.callout)
                                .foregroundColor(palette.secondaryText)
                        } else {
                            ForEach(deep.oldDownloads) { old in
                                HStack(spacing: 10) {
                                    Text(old.ageBucket)
                                        .font(.system(size: 10, weight: .semibold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background((old.ageDays >= 90 ? Color.orange : Color.blue).opacity(0.14))
                                        .foregroundColor(old.ageDays >= 90 ? .orange : .blue)
                                        .cornerRadius(5)
                                    Text(old.item.name)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(palette.primaryText)
                                        .lineLimit(1)
                                    Spacer()
                                    Text("\(old.ageDays)d • \(ByteFormatter.formatBytes(old.item.sizeBytes, mode: settings.memoryUnitMode))")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(palette.secondaryText)
                                    Button("Show in Finder") {
                                        monitor.revealInFinder(path: old.item.path, bundleURL: nil)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }
                                if old.id != deep.oldDownloads.last?.id { Divider().opacity(0.4) }
                            }
                        }
                    }
                }

                // Duplicate File Candidates (Read-Only Identification)
                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow(
                            "Duplicate File Candidates (Identification Only)",
                            subtitle: "Verified by exact byte size + streaming SHA-256 hash (1 MB – 250 MB). Never deletes anything.",
                            helpKey: "diag.duplicates",
                            palette: palette
                        )
                        if deep.duplicateGroups.isEmpty {
                            Text("No exact duplicates (1 MB – 250 MB) detected in scanned folders.")
                                .font(.callout)
                                .foregroundColor(palette.secondaryText)
                        } else {
                            ForEach(deep.duplicateGroups) { group in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text("\(group.paths.count) identical copies • \(ByteFormatter.formatBytes(group.sizeBytes, mode: settings.memoryUnitMode)) each")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(palette.primaryText)
                                        Spacer()
                                        Text("Potential saving: \(ByteFormatter.formatBytes(group.wastedBytes, mode: settings.memoryUnitMode))")
                                            .font(.caption2)
                                            .foregroundColor(.orange)
                                    }
                                    ForEach(group.paths, id: \.self) { path in
                                        HStack(spacing: 8) {
                                            Text(URL(fileURLWithPath: path).lastPathComponent)
                                                .font(.caption)
                                                .foregroundColor(palette.secondaryText)
                                                .lineLimit(1)
                                            Text("(\(URL(fileURLWithPath: path).deletingLastPathComponent().lastPathComponent))")
                                                .font(.caption2)
                                                .foregroundColor(palette.secondaryText.opacity(0.75))
                                            Spacer()
                                            Button("Show") {
                                                monitor.revealInFinder(path: path, bundleURL: nil)
                                            }
                                            .buttonStyle(.bordered)
                                            .controlSize(.mini)
                                        }
                                    }
                                }
                                .padding(8)
                                .background(palette.cardSubtle.opacity(0.6))
                                .cornerRadius(7)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 4. Diagnostic Report Export

    @ViewBuilder
    private var exportSection: some View {
        let previewText = renderCurrentReport()
        ClearCard(palette: palette) {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeaderRow(
                    "One-Click Diagnostic Report Export",
                    subtitle: "Review the live preview below before saving locally.",
                    helpKey: "diag.export",
                    palette: palette
                )

                HStack(spacing: 16) {
                    Picker("Format:", selection: $exportFormat) {
                        ForEach(ReportExportFormat.allCases) { f in
                            Text(f.rawValue).tag(f)
                        }
                    }
                    .frame(width: 240)

                    HStack(spacing: 4) {
                        Toggle("Hide username & home folder path", isOn: $redactPrivacy)
                            .toggleStyle(.checkbox)
                        HelpButton(topicID: "diag.redact", size: 13)
                    }

                    Spacer()

                    Button("Save Report...") {
                        saveReport(content: previewText)
                    }
                    .buttonStyle(.borderedProminent)
                }

                if !exportStatusMessage.isEmpty {
                    Text(exportStatusMessage)
                        .font(.caption)
                        .foregroundColor(exportStatusIsError ? .red : .green)
                }
            }
        }

        ClearCard(palette: palette, padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Live Preview (\(exportFormat.rawValue) • \(redactPrivacy ? "Privacy Redacted" : "Unredacted"))")
                    .font(.caption)
                    .foregroundColor(palette.secondaryText)
                ScrollView([.vertical, .horizontal]) {
                    Text(previewText)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(palette.primaryText)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .frame(height: 300)
                .background(palette.cardSubtle)
                .cornerRadius(8)
            }
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func batteryMiniTile(_ title: String, _ value: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(palette.secondaryText)
            Text(value).font(.system(size: 18, weight: .bold)).foregroundColor(palette.primaryText)
            Text(subtitle).font(.caption2).foregroundColor(palette.secondaryText)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.cardSubtle)
        .cornerRadius(9)
    }

    private func refreshSteps() {
        let snap = monitor.snapshot
        let pressureRank = snap.memoryPressure == .heavy ? 2 : (snap.memoryPressure == .busy ? 1 : 0)
        let thermalRank = snap.thermalLevel == .heavy ? 2 : (snap.thermalLevel == .busy ? 1 : 0)
        let bgCount = monitor.groupedApps.filter { $0.category == .background }.count
        let topApp = monitor.groupedApps.first(where: { $0.category == .apps }) ?? monitor.groupedApps.first
        steps = DiagnosticsEngine.runSixStepCheck(
            cpuPercent: snap.totalCPUPercent,
            memoryPressureRank: pressureRank,
            memoryUsedPercent: snap.memoryUsedPercent,
            swapUsedBytes: snap.swapUsedBytes,
            diskFreeBytes: snap.diskFreeBytes,
            diskTotalBytes: snap.diskTotalBytes,
            diskBytesPerSec: snap.diskTotalBytesPerSec,
            thermalRank: thermalRank,
            thermalLabel: snap.thermalLabel,
            startupCount: monitor.startupItems.count,
            backgroundCount: bgCount,
            topAppName: topApp?.displayName,
            healthScore: monitor.healthScoreReport.overallScore,
            verdictLabel: monitor.healthScoreReport.verdictLabel
        )
    }

    private func runStorageScan() {
        isScanningStorage = true
        DispatchQueue.global(qos: .utility).async {
            let report = StorageAnalyzer.scanUserFoldersDeep()
            DispatchQueue.main.async {
                storageDeepReport = report
                storageFolders = report.folders
                isScanningStorage = false
                hasScannedStorage = true
            }
        }
    }

    private func buildReportModel() -> DiagnosticReportModel {
        let snap = monitor.snapshot
        let currentSteps = steps.isEmpty ? [] : steps
        let topLines = Array(monitor.groupedApps.prefix(10)).map { g in
            DiagnosticAppLine(
                name: g.displayName,
                memoryText: ByteFormatter.formatBytes(g.totalMemoryBytes, mode: settings.memoryUnitMode),
                cpuText: String(format: "%.1f%%", g.totalCPUPercent),
                category: g.category.rawValue,
                isProtected: g.isProtectedSystem
            )
        }
        let batterySummary: String
        if !batteryDetails.hasBattery {
            batterySummary = "Desktop / Wall Power (AC)"
        } else {
            let cycles = batteryDetails.cycleCount.map { ", \($0) cycles" } ?? ""
            batterySummary = "\(batteryDetails.chargePercent)% (\(batteryDetails.isCharging ? "Charging" : (batteryDetails.isOnACPower ? "AC" : "Battery"))), \(batteryDetails.healthLabel)\(cycles)"
        }
        let livePowerSummary: String = {
            let pwr = snap.livePower
            var parts: [String] = []
            if settings.livePowerSourceMode != .standard, let smc = pwr.smcPower {
                if let total = smc.systemTotalWatts {
                    parts.append(String(format: "SMC PSTR %.2f W (live 1s)", total))
                }
                if let dc = smc.dcInWatts {
                    parts.append(String(format: "DC-In %.2f W", dc))
                }
            }
            if let chip = pwr.chipPower, settings.livePowerSourceMode == .liveChip {
                if chip.isGPUOnlyRestricted {
                    parts.append(String(format: "Live GPU %.2f W (CPU/ANE restricted by macOS)", chip.gpuWatts))
                } else if !chip.isCPURestricted {
                    parts.append(String(format: "Chip %.1f W (CPU %.1f / GPU %.1f / ANE %.1f)", chip.totalSoCWatts, chip.cpuWatts, chip.gpuWatts, chip.aneWatts))
                }
            }
            if let load = pwr.systemLoadWatts, load > 0 {
                parts.append(String(format: "%.1f W (%@)", load, pwr.sourceLabel))
            } else if let bw = pwr.batteryWatts {
                parts.append(String(format: "%+.1f W battery flow", bw))
            }
            if let rated = pwr.adapterRatedWatts, pwr.isExternalConnected {
                parts.append("\(rated) W adapter")
            }
            return parts.joined(separator: " • ")
        }()
        let mountedDisksSummary = monitor.mountedVolumes
            .map { "\($0.name) (\($0.kindLabel)): \(ByteFormatter.formatDiskGB($0.freeBytes)) free / \(ByteFormatter.formatDiskGB($0.totalBytes))" }
            .joined(separator: " | ")
        let networkInterfacesSummary = snap.networkInterfaces
            .map { "\($0.label) (\($0.name)\($0.isVirtualVPN ? ", VPN" : "")): ↓ \(ByteFormatter.formatRate($0.inBytesPerSec)) ↑ \(ByteFormatter.formatRate($0.outBytesPerSec))" }
            .joined(separator: " | ")
        return DiagnosticReportModel(
            generatedAt: Date(),
            appVersion: AppInfo.version,
            buildNumber: AppInfo.buildNumber,
            architecture: AppInfo.architectureName,
            macOSVersion: AppInfo.macOSVersionString,
            hardwareModel: snap.hardwareModel,
            healthScore: monitor.healthScoreReport.overallScore,
            verdictLabel: monitor.healthScoreReport.verdictLabel,
            cpuPercent: snap.totalCPUPercent,
            memoryUsedPercent: snap.memoryUsedPercent,
            memoryPressureLabel: snap.memoryPressure.rawValue,
            swapText: ByteFormatter.formatBytes(snap.swapUsedBytes, mode: .auto),
            diskFreeGB: Double(snap.diskFreeBytes) / 1_000_000_000.0,
            diskTotalGB: Double(snap.diskTotalBytes) / 1_000_000_000.0,
            thermalLabel: snap.thermalLabel,
            uptimeText: DurationFormatter.format(snap.uptimeSeconds),
            startupItemCount: monitor.startupItems.count,
            unreadableProcessCount: snap.unreadableProcessCount,
            selfOverheadText: String(
                format: "%.1f%% CPU, %@, %.1f ms/scan",
                snap.selfCPUPercent,
                ByteFormatter.formatBytes(snap.selfMemoryBytes, mode: .auto),
                snap.sampleDurationMs
            ),
            batterySummary: batterySummary,
            livePowerSummary: livePowerSummary,
            mountedDisksSummary: mountedDisksSummary,
            networkInterfacesSummary: networkInterfacesSummary,
            steps: currentSteps,
            topApps: topLines
        )
    }

    private func renderCurrentReport() -> String {
        let model = buildReportModel()
        let user = NSUserName()
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        switch exportFormat {
        case .html:
            return DiagnosticsEngine.renderHTML(model, redact: redactPrivacy, username: user, homeDirectory: home)
        case .txt:
            return DiagnosticsEngine.renderTXT(model, redact: redactPrivacy, username: user, homeDirectory: home)
        case .json:
            return DiagnosticsEngine.renderJSON(model, redact: redactPrivacy, username: user, homeDirectory: home)
        }
    }

    private func saveReport(content: String) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "ClearTask_Diagnostic_Report_v\(AppInfo.version)_Build\(AppInfo.buildNumber).\(exportFormat.fileExtension)"
        switch exportFormat {
        case .html: panel.allowedContentTypes = [.html]
        case .txt: panel.allowedContentTypes = [.plainText]
        case .json: panel.allowedContentTypes = [.json]
        }
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try content.write(to: url, atomically: true, encoding: .utf8)
                exportStatusIsError = false
                exportStatusMessage = "Saved report locally to \(url.lastPathComponent)"
            } catch {
                exportStatusIsError = true
                exportStatusMessage = "Could not save report: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - Privacy & Trust Center View

struct PrivacyTrustView: View {
    @ObservedObject var monitor: SystemMonitor
    @ObservedObject var alertManager: AlertManager
    let palette: ThemePalette
    @State private var copiedCmd = false

    private let offlineCheckCommand = "lsof -nP -i -a -p $(pgrep -x ClearTask | head -n1) || echo \"0 open network sockets\""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ClearCard(palette: palette, padding: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 30))
                                .foregroundColor(.green)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text("Privacy & Trust Center")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundColor(palette.primaryText)
                                    HelpButton(topicID: "nav.privacy", size: 15)
                                }
                                Text("ClearTask is strictly 100% offline. Nothing you run, type, browse, or export leaves your Mac.")
                                    .font(.callout)
                                    .foregroundColor(palette.secondaryText)
                            }
                            Spacer()
                        }

                        HStack(spacing: 10) {
                            trustPill("100% Offline", icon: "wifi.slash", color: .green)
                            trustPill("No Admin Required", icon: "person.badge.shield.checkmark.fill", color: .blue)
                            trustPill("Zero Cloud Accounts", icon: "icloud.slash.fill", color: .teal)
                            trustPill("No Telemetry / Ads", icon: "eye.slash.fill", color: .purple)
                        }
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow("What ClearTask Reads (Locally Only)", helpKey: "nav.privacy", palette: palette)
                        bullet("CPU, Memory Pressure, Swap, and uptime via Apple's Mach / sysctl APIs.")
                        bullet("App names, PIDs, memory, disk I/O, and wakeup counts via libproc (standard-user scope only).")
                        bullet("Physical network interface byte totals via getifaddrs (en0/en1 speed only — never packet contents).")
                        bullet("Battery charge, cycle count, capacity, and live PowerTelemetryData watts (when exposed) via AppleSmartBattery IOKit (zero sudo).")
                        bullet("Optional Live System Power (AppleSMC PSTR/PDTR every 1s on Apple Silicon) and optional Live Chip Power (IOReport Energy Model) — both read-only, zero sudo, switchable to Standard AppleSmartBattery-only mode anytime in Settings, Live Charts, or Diagnostics → Battery.")
                        bullet("Mounted internal & external volume free/total capacity (read-only) and NWPathMonitor interface types (zero packet reading).")
                        bullet("Startup .plist metadata in LaunchAgents & LaunchDaemons (read-only).")
                        bullet("Home folder sizes & streaming SHA-256 duplicate hashes ONLY when you press Scan My Storage (read-only; Downloads/Desktop/Movies/Documents, capped at 60 hashed files).")
                        bullet("Start at Login status via Apple's macOS 13+ SMAppService only (strictly OFF by default).")
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow("What ClearTask NEVER Reads or Does", helpKey: "about.permissions", palette: palette)
                        bullet("Never reads browser history, URLs, passwords, Keychain, emails, or document contents.")
                        bullet("Never makes internet requests, sends analytics, or connects to any server.")
                        bullet("Never cleans RAM artificially, deletes files automatically, or auto-kills apps.")
                        bullet("Never modifies startup items or requests sudo/root privileges.")
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderRow("Where Data Is Stored & Permissions", helpKey: "about.permissions", palette: palette)
                        bullet("Preferences & Custom Themes: standard local macOS UserDefaults (\(AppInfo.bundleIdentifier)), including custom palette overrides and up to 10 saved presets (ct.customPalette, ct.savedPalettes).")
                        bullet("Charts & App Profiles: temporary RAM only (unless you opt in to Local 7-Day Trend Storage in Settings, saved as 0600 file at ~/Library/Application Support/ClearTask/trends_7d.json).")
                        bullet("Exported Reports, Palettes & Guide: saved strictly where you choose via the macOS Save dialog (reports are redacted by default).")
                        bullet("Start at Login (SMAppService): opt-in only — view or manage anytime in Settings or System Settings → General → Login Items.")
                        HStack {
                            Text("Notification Permission: \(alertManager.permissionLabel)")
                                .font(.callout)
                                .foregroundColor(palette.primaryText)
                            Spacer()
                            Button("Open Notification Settings") {
                                monitor.openNotificationSettings()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(.top, 4)
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            SectionHeaderRow(
                                "Action Safety Log (This Session)",
                                subtitle: "Records Quit Gently, Force Quit, Blocked (Protected / PID Reused), and Denied (EPERM) events.",
                                helpKey: "safety.action_log",
                                palette: palette
                            )
                            Button("Clear Log") {
                                monitor.clearAuditLog()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(monitor.actionAuditLog.isEmpty)
                        }

                        if monitor.actionAuditLog.isEmpty {
                            Text("No Quit or Force Quit actions attempted yet in this session.")
                                .font(.callout)
                                .foregroundColor(palette.secondaryText)
                        } else {
                            ForEach(monitor.actionAuditLog) { item in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: item.resultLabel.hasPrefix("Blocked") ? "shield.lefthalf.filled" : (item.resultLabel == "Sent" ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"))
                                        .foregroundColor(item.resultLabel == "Sent" ? .green : .orange)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(item.actionLabel): \(item.targetName) (PID \(item.pid)) — \(item.resultLabel)")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(palette.primaryText)
                                        Text(item.detail)
                                            .font(.caption2)
                                            .foregroundColor(palette.secondaryText)
                                    }
                                    Spacer()
                                    Text(item.timestamp, style: .time)
                                        .font(.caption2)
                                        .foregroundColor(palette.secondaryText)
                                }
                                if item.id != monitor.actionAuditLog.last?.id {
                                    Divider().opacity(0.4)
                                }
                            }
                        }
                    }
                }

                ClearCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderRow(
                            "Verify Offline Operation Yourself",
                            subtitle: "Run this read-only Terminal command while ClearTask is open. Seeing \"0 open network sockets\" confirms zero network connections.",
                            helpKey: "privacy.verify",
                            palette: palette
                        )
                        HStack {
                            Text(offlineCheckCommand)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(palette.primaryText)
                                .textSelection(.enabled)
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(palette.cardSubtle)
                                .cornerRadius(7)
                            Button(copiedCmd ? "Copied!" : "Copy Command") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(offlineCheckCommand, forType: .string)
                                copiedCmd = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { copiedCmd = false }
                            }
                            .buttonStyle(.borderedProminent)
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

    @ViewBuilder
    private func trustPill(_ title: String, icon: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.caption).foregroundColor(color)
            Text(title).font(.caption).fontWeight(.semibold).foregroundColor(palette.primaryText)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.12))
        .cornerRadius(999)
    }

    @ViewBuilder
    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•").foregroundColor(.accentColor)
            Text(text).font(.callout).foregroundColor(palette.secondaryText)
        }
    }
}
