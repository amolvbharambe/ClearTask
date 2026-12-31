import AppKit
import Combine
import SwiftUI

final class MenuBarController: NSObject, NSPopoverDelegate {
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var cancellables = Set<AnyCancellable>()
    private weak var monitor: SystemMonitor?
    private weak var settings: AppSettings?
    private var onOpenMainWindow: (() -> Void)?
    private var lastButtonKey: String = ""

    func configure(
        monitor: SystemMonitor,
        settings: AppSettings,
        onOpenMainWindow: @escaping () -> Void
    ) {
        self.monitor = monitor
        self.settings = settings
        self.onOpenMainWindow = onOpenMainWindow

        popover.behavior = .transient
        popover.delegate = self
        popover.contentSize = NSSize(width: 348, height: 340)
        popover.contentViewController = nil

        setEnabled(settings.showMenuBarMonitor)

        cancellables.removeAll()
        monitor.$snapshot
            .receive(on: DispatchQueue.main)
            .sink { [weak self] snap in
                self?.updateButton(snapshot: snap)
            }
            .store(in: &cancellables)

        settings.$isPaused
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                if let snap = self?.monitor?.snapshot {
                    self?.updateButton(snapshot: snap)
                }
            }
            .store(in: &cancellables)
    }

    func setEnabled(_ enabled: Bool) {
        if enabled {
            if statusItem == nil {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                if let button = item.button {
                    button.target = self
                    button.action = #selector(togglePopover(_:))
                    button.imagePosition = .imageLeading
                    button.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
                }
                statusItem = item
                lastButtonKey = ""
            }
            if let snap = monitor?.snapshot {
                updateButton(snapshot: snap)
            }
        } else {
            popover.performClose(nil)
            popover.contentViewController = nil
            lastButtonKey = ""
            if let item = statusItem {
                NSStatusBar.system.removeStatusItem(item)
                statusItem = nil
            }
        }
    }

    private func updateButton(snapshot: SystemSnapshot) {
        guard let button = statusItem?.button else { return }
        let paused = settings?.isPaused ?? false
        let cpu = Int(snapshot.totalCPUPercent.rounded())
        let mem = Int(snapshot.memoryUsedPercent.rounded())
        let key = paused ? "paused" : (snapshot.isCalibrating ? "cal" : "\(cpu)-\(mem)-\(snapshot.overallHealth.rawValue)")
        guard key != lastButtonKey else { return }
        lastButtonKey = key

        if paused {
            button.title = " Paused"
            button.image = tintedSymbol("pause.circle.fill", color: .systemOrange)
        } else if snapshot.isCalibrating {
            button.title = " ..."
            button.image = tintedSymbol("circle.fill", color: .systemBlue, size: 8)
        } else {
            button.title = " \(cpu)% • \(mem)%"
            let color: NSColor
            switch snapshot.overallHealth {
            case .calm: color = .systemGreen
            case .busy: color = .systemOrange
            case .heavy: color = .systemRed
            }
            button.image = tintedSymbol("circle.fill", color: color, size: 8)
        }
        button.toolTip = "ClearTask — \(snapshot.overallHealth.rawValue) (Click for quick view)"
    }

    private func tintedSymbol(_ name: String, color: NSColor, size: CGFloat = 11) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        let img = NSImage(systemSymbolName: name, accessibilityDescription: "ClearTask Status")?
            .withSymbolConfiguration(config)
        img?.isTemplate = false
        return img
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            if popover.contentViewController == nil, let monitor = monitor, let settings = settings {
                popover.contentViewController = NSHostingController(
                    rootView: MenuBarPopoverView(
                        monitor: monitor,
                        status: monitor.statusState,
                        settings: settings,
                        onOpenMain: { [weak self] in
                            self?.popover.performClose(nil)
                            self?.onOpenMainWindow?()
                        }
                    )
                )
            }
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func popoverDidClose(_ notification: Notification) {
        popover.contentViewController = nil
    }
}

struct MenuBarPopoverView: View {
    @ObservedObject var monitor: SystemMonitor
    @ObservedObject var status: MonitorStatusState
    @ObservedObject var settings: AppSettings
    @Environment(\.colorScheme) private var systemScheme
    let onOpenMain: () -> Void

    private var palette: ThemePalette {
        ThemePalette.resolve(
            theme: settings.theme,
            systemScheme: systemScheme,
            accentPreset: settings.accentPreset,
            useCustomPalette: settings.useCustomPalette,
            custom: settings.customPalette
        )
    }

    private var topFour: [GroupedAppEntry] {
        let list = settings.hideSystemByDefault
            ? monitor.groupedApps.filter { $0.category != .system }
            : monitor.groupedApps
        return Array(list.prefix(4))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                StatusBadge(
                    level: monitor.snapshot.overallHealth,
                    customText: monitor.snapshot.isCalibrating
                        ? "Calibrating"
                        : "\(monitor.snapshot.overallHealth.rawValue) • \(monitor.healthScoreReport.overallScore)/100"
                )
                Spacer()
                Text(AppInfo.versionDisplay)
                    .font(.caption2)
                    .foregroundColor(palette.secondaryText)
                HelpButton(topicID: "menubar.popover", size: 13)
            }

            HStack(spacing: 8) {
                Text(monitor.snapshot.healthHeadline)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(palette.primaryText)
                Spacer()
                if status.isAutoSlowed && !settings.isPaused {
                    Text("Auto-Slow (5s)")
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.14))
                        .foregroundColor(.green)
                        .cornerRadius(5)
                        .help("Polling slowed to 5s to save battery while ClearTask is hidden or battery is below 20%.")
                }
            }

            if !monitor.snapshot.isCalibrating, let drag = monitor.healthScoreReport.topDragFactor {
                Text("Main factor: \(drag)")
                    .font(.caption2)
                    .foregroundColor(palette.secondaryText)
            }

            HStack(spacing: 8) {
                miniPill(
                    label: "CPU",
                    value: monitor.snapshot.isCalibrating ? "—" : String(format: "%.0f%%", monitor.snapshot.totalCPUPercent),
                    color: monitor.snapshot.totalCPUPercent >= 80 ? .red : (monitor.snapshot.totalCPUPercent >= 55 ? .orange : .blue)
                )
                miniPill(
                    label: "Memory",
                    value: String(format: "%.0f%%", monitor.snapshot.memoryUsedPercent),
                    color: monitor.snapshot.memoryPressure.color
                )
                miniPill(
                    label: "Thermal",
                    value: monitor.snapshot.thermalState == .nominal ? "Cool" : (monitor.snapshot.thermalState == .fair ? "Warm" : "Hot"),
                    color: monitor.snapshot.thermalLevel.color
                )
                miniPill(
                    label: "Disk Free",
                    value: ByteFormatter.formatDiskGB(monitor.snapshot.diskFreeBytes),
                    color: monitor.snapshot.diskFreeBytes < 10_000_000_000 ? .red : .green
                )
            }

            let powerMode = settings.livePowerSourceMode
            if let watts = monitor.snapshot.livePower.displayPrimaryWatts(mode: powerMode) {
                let pwr = monitor.snapshot.livePower
                let showingSMC = pwr.isShowingLiveSMC(mode: powerMode)
                let showingChip = pwr.isShowingLiveChip(mode: powerMode)
                let showingGPUOnly = pwr.isShowingLiveGPUOnly(mode: powerMode)
                let ageShort = TelemetryMath.powerAgeShort(lastUpdatedAt: pwr.lastUpdatedAt, now: monitor.snapshot.timestamp)
                let subText: String = {
                    if showingSMC {
                        let dcPart = pwr.smcPower?.dcInWatts.map { String(format: " • DC-In %.1fW", $0) } ?? ""
                        let gpuPart = showingGPUOnly ? (pwr.chipPower.map { String(format: " • GPU %.2fW", $0.gpuWatts) } ?? "") : ""
                        return "SMC PSTR 1s\(dcPart)\(gpuPart)"
                    }
                    if showingChip, let chip = pwr.chipPower {
                        return String(format: "CPU %.1f • GPU %.1f • ANE %.1f", chip.cpuWatts, chip.gpuWatts, chip.aneWatts)
                    }
                    let base = pwr.adapterRatedWatts.flatMap { pwr.isExternalConnected ? "\($0)W AC" : nil } ?? pwr.sourceLabel
                    let gpuPart = showingGPUOnly ? (pwr.chipPower.map { String(format: " • GPU %.2fW", $0.gpuWatts) } ?? "") : ""
                    let agePart = ageShort.isEmpty ? "" : " • \(ageShort)"
                    return base + gpuPart + agePart
                }()
                HStack(spacing: 6) {
                    Image(systemName: showingChip ? "cpu.fill" : (pwr.isExternalConnected ? "powerplug.fill" : "bolt.fill"))
                        .font(.caption2)
                        .foregroundColor(showingChip ? palette.accent : (pwr.isExternalConnected ? .green : .orange))
                    Text(String(format: "%@: %.1f W", showingChip ? "Live Chip" : "Live Power", watts))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(palette.primaryText)
                    Text(subText)
                        .font(.caption2)
                        .foregroundColor(palette.secondaryText)
                        .lineLimit(1)
                    Spacer()
                    HelpButton(topicID: "diag.live_power", size: 11)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(palette.cardSubtle)
                .cornerRadius(7)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Top Apps Right Now")
                    .font(.caption)
                    .foregroundColor(palette.secondaryText)

                ForEach(topFour) { item in
                    HStack(spacing: 8) {
                        AppIconThumbnail(bundleURL: item.bundleURL, category: item.category, size: 18)
                        Text(item.displayName)
                            .font(.system(size: 12))
                            .foregroundColor(palette.primaryText)
                            .lineLimit(1)
                        Spacer()
                        Text(ByteFormatter.formatBytes(item.totalMemoryBytes, mode: settings.memoryUnitMode))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(palette.secondaryText)
                    }
                }
            }

            Divider()

            HStack(spacing: 6) {
                Button("Open") {
                    onOpenMain()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("Explain") {
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.advisor.rawValue)
                    onOpenMain()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Check") {
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.diagnostics.rawValue)
                    onOpenMain()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(settings.isPaused ? "Resume" : "Pause") {
                    settings.isPaused.toggle()
                    monitor.restartTimer()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Button("Quit") {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 348)
        .background(palette.cardBackground)
    }

    @ViewBuilder
    private func miniPill(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundColor(palette.secondaryText)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(palette.cardSubtle)
        .cornerRadius(8)
    }
}
