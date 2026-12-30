import AppKit
import SwiftUI

final class ClearTaskAppDelegate: NSObject, NSApplicationDelegate {
    var shouldKeepAliveOnWindowClose: () -> Bool = { true }
    var onReopen: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return !shouldKeepAliveOnWindowClose()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            onReopen?()
        }
        return true
    }
}

/// Non-ObservableObject runtime container so WindowGroup & MainRootView NEVER
/// re-layout on every 2-second SystemMonitor tick.
final class AppRuntime {
    let alertManager = AlertManager()
    let monitor = SystemMonitor()
    let networkState = NetworkStateMonitor()
    let menuBarController = MenuBarController()
}

struct PendingQuitRequest: Identifiable {
    let id = UUID()
    let pid: Int32
    let displayName: String
    let isProtected: Bool
    let isForce: Bool
}

enum ActiveMainAlert: Identifiable {
    case quit(TerminationTarget)
    case feedback(title: String, message: String)

    var id: String {
        switch self {
        case .quit(let req): return "quit-\(req.id.uuidString)"
        case .feedback(let title, let msg): return "fb-\(title)-\(msg)"
        }
    }
}

@main
struct ClearTaskApp: App {
    @NSApplicationDelegateAdaptor(ClearTaskAppDelegate.self) private var appDelegate
    @StateObject private var settings = AppSettings()
    private let runtime = AppRuntime()

    private func bringMainWindowToFront() {
        NSApp.setActivationPolicy(.regular)
        if let win = NSApp.windows.first(where: { $0.canBecomeMain }) {
            win.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup(AppInfo.appName) {
            MainRootView(
                monitor: runtime.monitor,
                settings: settings,
                alertManager: runtime.alertManager,
                networkState: runtime.networkState,
                menuBarController: runtime.menuBarController
            )
            .preferredColorScheme(settings.theme.preferredColorScheme)
            .dynamicTypeSize(settings.largerTextMode ? .xxLarge : .large)
            .frame(minWidth: 960, minHeight: 650)
            .onAppear {
                let capturedSettings = settings
                appDelegate.shouldKeepAliveOnWindowClose = { [weak capturedSettings] in
                    capturedSettings?.showMenuBarMonitor ?? false
                }
                appDelegate.onReopen = {
                    bringMainWindowToFront()
                }
                runtime.monitor.attach(settings: settings, alertManager: runtime.alertManager)
                runtime.menuBarController.configure(monitor: runtime.monitor, settings: settings) {
                    bringMainWindowToFront()
                }
                if settings.startMenuBarOnly && settings.showMenuBarMonitor {
                    DispatchQueue.main.async {
                        NSApp.setActivationPolicy(.accessory)
                        for win in NSApp.windows where win.canBecomeMain {
                            win.orderOut(nil)
                        }
                    }
                }
            }
        }
        .defaultSize(width: 1140, height: 740)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About \(AppInfo.appName) (\(AppInfo.versionDisplay))") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectAboutTab, object: nil)
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.settings.rawValue)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            CommandMenu("Navigate") {
                Button("Overview") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.overview.rawValue)
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("Apps & Tasks") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.apps.rawValue)
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("Explain My Mac") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.advisor.rawValue)
                }
                .keyboardShortcut("3", modifiers: .command)

                Button("Live Charts") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.charts.rawValue)
                }
                .keyboardShortcut("4", modifiers: .command)

                Button("Diagnostics & Reports") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.diagnostics.rawValue)
                }
                .keyboardShortcut("5", modifiers: .command)

                Button("End-User Guide") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.guide.rawValue)
                }
                .keyboardShortcut("6", modifiers: .command)
            }
            CommandMenu("Monitor") {
                Button("Refresh Now") {
                    runtime.monitor.refreshNow(forceFreshSensors: true)
                }
                .keyboardShortcut("r", modifiers: .command)

                Button(settings.isPaused ? "Resume Monitoring" : "Pause Monitoring") {
                    settings.isPaused.toggle()
                    runtime.monitor.restartTimer()
                }
                .keyboardShortcut("p", modifiers: .command)
            }
            CommandGroup(replacing: .help) {
                Button("\(AppInfo.appName) End-User Guide (\(AppInfo.versionDisplay))…") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.guide.rawValue)
                }
                .keyboardShortcut("?", modifiers: [.command, .shift])

                Button("Tips & Tricks") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.tips.rawValue)
                }

                Divider()

                Button("Recent Changes (\(AppInfo.versionDisplay))") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectChangesSection, object: 0)
                }

                Button("Version History") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectChangesSection, object: 1)
                }

                Button("Privacy & Trust Center") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.privacy.rawValue)
                }

                Divider()

                Button("About \(AppInfo.appName) (\(AppInfo.versionDisplay))") {
                    bringMainWindowToFront()
                    NotificationCenter.default.post(name: .ctSelectAboutTab, object: nil)
                }
            }
        }
    }
}

extension Notification.Name {
    static let ctSelectAboutTab = Notification.Name("com.amolvbharambe.cleartask.selectAboutTab")
    static let ctSelectTab = Notification.Name("com.amolvbharambe.cleartask.selectTab")
    static let ctSelectChangesSection = Notification.Name("com.amolvbharambe.cleartask.selectChangesSection")
}

// MARK: - Isolated Leaf Views (Only these redraw on live ticks)

private struct ActionBannerLeafView: View {
    @ObservedObject var status: MonitorStatusState
    let palette: ThemePalette
    let onDismiss: () -> Void

    var body: some View {
        if let banner = status.lastActionBanner {
            HStack(spacing: 8) {
                Image(systemName: banner.isWarning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundColor(banner.isWarning ? .orange : .green)
                Text(banner.message)
                    .font(.callout)
                    .foregroundColor(palette.primaryText)
                Spacer()
                Button("Dismiss", action: onDismiss)
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundColor(palette.accent)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(banner.isWarning ? Color.orange.opacity(0.14) : Color.green.opacity(0.14))
            Divider().opacity(0.4)
        }
    }
}

private struct SidebarStatusBadgeLeafView: View {
    @ObservedObject var status: MonitorStatusState

    var body: some View {
        StatusBadge(level: status.overallHealth, customText: status.overallHealth.rawValue)
    }
}

private struct DataQualityPillLeafView: View {
    @ObservedObject var status: MonitorStatusState
    @ObservedObject var settings: AppSettings

    var body: some View {
        if settings.isPaused {
            HStack(spacing: 5) {
                Circle()
                    .fill(Color.orange)
                    .frame(width: 7, height: 7)
                Text("Paused")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.orange)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.orange.opacity(0.13))
            .cornerRadius(999)
            .accessibilityLabel("Data quality Paused")
        } else {
            let effective = status.isAutoSlowed ? max(5.0, settings.refreshInterval) : settings.refreshInterval
            let interval = settings.ecoModeEnabled ? max(2.0, effective) : 1.0
            TimelineView(.periodic(from: .now, by: interval)) { context in
                let freshness = TelemetryMath.evaluateFreshness(
                    lastSampleDate: status.lastSampleDate,
                    refreshInterval: effective,
                    isPaused: settings.isPaused,
                    isCalibrating: status.isCalibrating,
                    now: context.date
                )
                let ageSec = status.lastSampleDate.map { max(0, Int(context.date.timeIntervalSince($0))) } ?? 0
                let color: Color = {
                    switch freshness {
                    case .live: return .green
                    case .calibrating: return .blue
                    case .aging, .paused: return .orange
                    case .stale: return .red
                    }
                }()
                HStack(spacing: 5) {
                    Circle()
                        .fill(color)
                        .frame(width: 7, height: 7)
                    Text(freshness == .calibrating
                         ? "Calibrating..."
                         : (status.isAutoSlowed
                            ? "\(freshness.rawValue) (5s) • \(ageSec)s"
                            : "\(freshness.rawValue) • \(ageSec)s ago"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(color)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(color.opacity(0.13))
                .cornerRadius(999)
                .accessibilityLabel("Data quality \(freshness.rawValue), last updated \(ageSec) seconds ago")
            }
            .id("\(settings.ecoModeEnabled)-\(effective)")
        }
    }
}

struct MainRootView: View {
    let monitor: SystemMonitor
    @ObservedObject var settings: AppSettings
    let alertManager: AlertManager
    let networkState: NetworkStateMonitor
    let menuBarController: MenuBarController
    @Environment(\.colorScheme) private var systemScheme

    @State private var selectedTab: SidebarTab = .overview
    @State private var changesSection: Int = 0
    @State private var activeAlert: ActiveMainAlert? = nil

    private var palette: ThemePalette {
        ThemePalette.resolve(
            theme: settings.theme,
            systemScheme: systemScheme,
            accentPreset: settings.accentPreset,
            useCustomPalette: settings.useCustomPalette,
            custom: settings.customPalette
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            // Custom theme-safe sidebar (keeps pure #000000 AMOLED & custom palettes consistent!)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9)
                            .fill(
                                LinearGradient(
                                    colors: [palette.accent, Color.teal],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 30, height: 30)
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(AppInfo.appName)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(palette.primaryText)
                        Text(AppInfo.versionDisplay)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(palette.secondaryText)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 14)
                .padding(.bottom, 8)

                Divider().opacity(0.5).padding(.horizontal, 10)

                ScrollView {
                    VStack(alignment: .leading, spacing: 3) {
                        sidebarSectionLabel("MONITOR")
                        sidebarItem(.overview)
                        sidebarItem(.apps)
                        sidebarItem(.advisor)
                        sidebarItem(.charts)

                        sidebarSectionLabel("MANAGE")
                        sidebarItem(.startup)
                        sidebarItem(.diagnostics)
                        sidebarItem(.alerts)

                        sidebarSectionLabel("GUIDE & APP")
                        sidebarItem(.privacy)
                        sidebarItem(.guide)
                        sidebarItem(.tips)
                        sidebarItem(.changes)
                        sidebarItem(.settings)
                        sidebarItem(.about)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }

                Spacer()

                // Compact live status footer (isolated leaf badge)
                ClearCard(palette: palette, padding: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            SidebarStatusBadgeLeafView(status: monitor.statusState)
                            Spacer()
                            Button {
                                monitor.refreshNow(forceFreshSensors: true)
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .buttonStyle(.plain)
                            .help("Refresh Now (Cmd + R)")

                            Button {
                                settings.isPaused.toggle()
                                monitor.restartTimer()
                            } label: {
                                Image(systemName: settings.isPaused ? "play.fill" : "pause.fill")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .buttonStyle(.plain)
                            .help("Pause / Resume Monitoring (Cmd + P)")
                        }
                        Text("\(AppInfo.shortArchTag) • Offline")
                            .font(.system(size: 10))
                            .foregroundColor(palette.secondaryText)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
            }
            .frame(width: 214)
            .background(palette.sidebarBackground)

            Divider().opacity(0.45)

            // Main Content Pane
            VStack(spacing: 0) {
                ActionBannerLeafView(status: monitor.statusState, palette: palette) {
                    monitor.dismissBanner()
                }

                // Top compact header bar
                HStack(spacing: 10) {
                    Text(selectedTab.rawValue)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(palette.primaryText)
                    HelpButton(topicID: selectedTab.helpKey, size: 14)

                    Spacer()

                    DataQualityPillLeafView(status: monitor.statusState, settings: settings)
                    HelpButton(topicID: "data.quality", size: 13)

                    Button {
                        monitor.refreshNow(forceFreshSensors: true)
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityLabel("Refresh readings now")
                    HelpButton(topicID: "action.refresh_now", size: 13)

                    Button {
                        settings.isPaused.toggle()
                        monitor.restartTimer()
                    } label: {
                        Label(settings.isPaused ? "Resume" : "Pause", systemImage: settings.isPaused ? "play.fill" : "pause.fill")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityLabel(settings.isPaused ? "Resume live monitoring" : "Pause live monitoring")
                    HelpButton(topicID: "action.pause", size: 13)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(palette.cardBackground)

                Divider().opacity(0.45)

                // Active View
                Group {
                    switch selectedTab {
                    case .overview:
                        OverviewView(
                            monitor: monitor,
                            settings: settings,
                            networkState: networkState,
                            palette: palette,
                            onOpenTab: { tab in selectedTab = tab },
                            onRequestQuit: requestQuit
                        )
                    case .apps:
                        AppsProcessesView(
                            monitor: monitor,
                            settings: settings,
                            palette: palette,
                            onRequestQuit: requestQuit
                        )
                    case .advisor:
                        AdvisorView(
                            monitor: monitor,
                            palette: palette,
                            onOpenApps: { selectedTab = .apps },
                            onRequestQuit: requestQuit
                        )
                    case .charts:
                        ChartsView(
                            monitor: monitor,
                            settings: settings,
                            networkState: networkState,
                            palette: palette
                        )
                    case .startup:
                        StartupItemsView(
                            monitor: monitor,
                            palette: palette
                        )
                    case .diagnostics:
                        DiagnosticsHubView(
                            monitor: monitor,
                            settings: settings,
                            palette: palette
                        )
                    case .alerts:
                        AlertsView(
                            monitor: monitor,
                            settings: settings,
                            alertManager: alertManager,
                            palette: palette
                        )
                    case .privacy:
                        PrivacyTrustView(
                            monitor: monitor,
                            alertManager: alertManager,
                            palette: palette
                        )
                    case .guide:
                        UserGuideView(
                            palette: palette,
                            onOpenTab: { tab in selectedTab = tab }
                        )
                    case .tips:
                        TipsAndTricksView(palette: palette)
                    case .changes:
                        ChangesView(palette: palette, selectedSection: $changesSection)
                    case .settings:
                        SettingsView(
                            monitor: monitor,
                            status: monitor.statusState,
                            settings: settings,
                            palette: palette,
                            onMenuBarToggle: { enabled in
                                menuBarController.setEnabled(enabled)
                            },
                            onOpenTab: { tab in selectedTab = tab }
                        )
                    case .about:
                        AboutView(
                            status: monitor.statusState,
                            palette: palette,
                            onOpenTab: { tab in selectedTab = tab }
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(palette.background)
        }
        .tint(palette.accent)
        .onReceive(NotificationCenter.default.publisher(for: .ctSelectAboutTab)) { _ in
            selectedTab = .about
        }
        .onReceive(NotificationCenter.default.publisher(for: .ctSelectTab)) { note in
            if let raw = note.object as? String, let tab = SidebarTab(rawValue: raw) {
                selectedTab = tab
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .ctSelectChangesSection)) { note in
            if let idx = note.object as? Int {
                changesSection = idx
                selectedTab = .changes
            }
        }
        .alert(item: $activeAlert) { alert in
            switch alert {
            case .quit(let req):
                if req.isProtected {
                    return Alert(
                        title: Text("Protected System Service"),
                        message: Text("\(req.displayName) is essential for macOS. ClearTask blocked stopping it to protect your Mac."),
                        dismissButton: .default(Text("OK"))
                    )
                } else if req.isForce {
                    return Alert(
                        title: Text("Force Quit \(req.displayName)?"),
                        message: Text("This stops \(req.displayName) immediately with zero warning. ANY unsaved work in this app will be lost and cannot be undone.\n\nClearTask re-verifies PID \(req.pid) and its start time right before stopping so a reused PID is never hit.\n\nOnly use Force Quit if the app is completely frozen."),
                        primaryButton: .destructive(Text("Force Quit Now")) {
                            let res = monitor.executeTermination(target: req)
                            handleActionResult(res)
                        },
                        secondaryButton: .cancel()
                    )
                } else {
                    return Alert(
                        title: Text("Quit \(req.displayName) Gently?"),
                        message: Text("ClearTask will re-verify PID \(req.pid) and politely ask \(req.displayName) to close (just like Cmd + Q), giving it a chance to save open files.\n\nYou can reopen it anytime from Dock or Spotlight."),
                        primaryButton: .default(Text("Quit Gently")) {
                            let res = monitor.executeTermination(target: req)
                            handleActionResult(res)
                        },
                        secondaryButton: .cancel()
                    )
                }
            case .feedback(let title, let message):
                return Alert(
                    title: Text(title),
                    message: Text(message),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }

    @ViewBuilder
    private func sidebarSectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(palette.secondaryText.opacity(0.8))
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 2)
    }

    @ViewBuilder
    private func sidebarItem(_ tab: SidebarTab) -> some View {
        let isSelected = selectedTab == tab
        Button {
            selectedTab = tab
        } label: {
            HStack(spacing: 9) {
                Image(systemName: tab.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(isSelected ? .white : palette.accent)
                    .frame(width: 18)
                Text(tab.rawValue)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? .white : palette.primaryText)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(isSelected ? palette.accent : Color.clear)
            .cornerRadius(8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func requestQuit(pid: Int32, name: String, isProtected: Bool, isForce: Bool) {
        let match = monitor.processes.first(where: { $0.pid == pid })
        let target = TerminationTarget(
            pid: pid,
            expectedStartSec: match?.startTimeSec ?? 0,
            expectedStartUSec: match?.startTimeUSec ?? 0,
            expectedRawName: match?.name ?? "",
            displayName: name,
            isProtected: isProtected || (match?.isProtectedSystem ?? false),
            isForce: isForce
        )
        activeAlert = .quit(target)
    }

    private func handleActionResult(_ result: ProcessActionResult) {
        switch result {
        case .success:
            break
        case .needsAdminOrProtected(let msg):
            DispatchQueue.main.async {
                activeAlert = .feedback(title: "macOS Protected This Item", message: msg)
            }
        case .failure(let msg):
            DispatchQueue.main.async {
                activeAlert = .feedback(title: "Could Not Complete Action", message: msg)
            }
        }
    }
}
