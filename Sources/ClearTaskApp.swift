import AppKit
import SwiftUI

final class ClearTaskAppDelegate: NSObject, NSApplicationDelegate {
    var shouldKeepAliveOnWindowClose: () -> Bool = { true }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return !shouldKeepAliveOnWindowClose()
    }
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
    @StateObject private var alertManager = AlertManager()
    @StateObject private var monitor = SystemMonitor()
    @StateObject private var networkState = NetworkStateMonitor()
    private let menuBarController = MenuBarController()

    var body: some Scene {
        WindowGroup(AppInfo.appName) {
            MainRootView(
                monitor: monitor,
                settings: settings,
                alertManager: alertManager,
                networkState: networkState,
                menuBarController: menuBarController
            )
            .preferredColorScheme(settings.theme.preferredColorScheme)
            .dynamicTypeSize(settings.largerTextMode ? .xxLarge : .large)
            .frame(minWidth: 960, minHeight: 650)
            .onAppear {
                let capturedSettings = settings
                appDelegate.shouldKeepAliveOnWindowClose = { [weak capturedSettings] in
                    capturedSettings?.showMenuBarMonitor ?? false
                }
                monitor.attach(settings: settings, alertManager: alertManager)
                menuBarController.configure(monitor: monitor, settings: settings) {
                    NSApp.setActivationPolicy(.regular)
                    if let win = NSApp.windows.first(where: { $0.canBecomeMain }) {
                        win.makeKeyAndOrderFront(nil)
                    }
                    NSApp.activate(ignoringOtherApps: true)
                }
            }
        }
        .defaultSize(width: 1140, height: 740)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About \(AppInfo.appName) (\(AppInfo.versionDisplay))") {
                    NotificationCenter.default.post(name: .ctSelectAboutTab, object: nil)
                }
            }
            CommandMenu("Navigate") {
                Button("Overview") {
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.overview.rawValue)
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("Apps & Tasks") {
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.apps.rawValue)
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("Explain My Mac") {
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.advisor.rawValue)
                }
                .keyboardShortcut("3", modifiers: .command)

                Button("Live Charts") {
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.charts.rawValue)
                }
                .keyboardShortcut("4", modifiers: .command)

                Button("Diagnostics & Reports") {
                    NotificationCenter.default.post(name: .ctSelectTab, object: SidebarTab.diagnostics.rawValue)
                }
                .keyboardShortcut("5", modifiers: .command)
            }
            CommandMenu("Monitor") {
                Button("Refresh Now") {
                    monitor.refreshNow(forceFreshSensors: true)
                }
                .keyboardShortcut("r", modifiers: .command)

                Button(settings.isPaused ? "Resume Monitoring" : "Pause Monitoring") {
                    settings.isPaused.toggle()
                    monitor.restartTimer()
                }
                .keyboardShortcut("p", modifiers: .command)
            }
        }
    }
}

extension Notification.Name {
    static let ctSelectAboutTab = Notification.Name("com.amolvbharambe.cleartask.selectAboutTab")
    static let ctSelectTab = Notification.Name("com.amolvbharambe.cleartask.selectTab")
}

struct MainRootView: View {
    @ObservedObject var monitor: SystemMonitor
    @ObservedObject var settings: AppSettings
    @ObservedObject var alertManager: AlertManager
    @ObservedObject var networkState: NetworkStateMonitor
    let menuBarController: MenuBarController
    @Environment(\.colorScheme) private var systemScheme

    @State private var selectedTab: SidebarTab = .overview
    @State private var activeAlert: ActiveMainAlert? = nil

    private var palette: ThemePalette {
        ThemePalette.resolve(theme: settings.theme, systemScheme: systemScheme)
    }

    var body: some View {
        HStack(spacing: 0) {
            // Custom theme-safe sidebar (keeps pure #000000 AMOLED consistent!)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9)
                            .fill(
                                LinearGradient(
                                    colors: [Color.blue, Color.teal],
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
                        sidebarItem(.tips)
                        sidebarItem(.changes)
                        sidebarItem(.settings)
                        sidebarItem(.about)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }

                Spacer()

                // Compact live status footer
                ClearCard(palette: palette, padding: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            StatusBadge(level: monitor.snapshot.overallHealth, customText: monitor.snapshot.overallHealth.rawValue)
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
                // Action feedback banner
                if let banner = monitor.lastActionBanner {
                    HStack(spacing: 8) {
                        Image(systemName: banner.isWarning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .foregroundColor(banner.isWarning ? .orange : .green)
                        Text(banner.message)
                            .font(.callout)
                            .foregroundColor(palette.primaryText)
                        Spacer()
                        Button("Dismiss") {
                            monitor.lastActionBanner = nil
                        }
                        .buttonStyle(.plain)
                        .font(.caption)
                        .foregroundColor(.accentColor)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(banner.isWarning ? Color.orange.opacity(0.14) : Color.green.opacity(0.14))
                    Divider().opacity(0.4)
                }

                // Top compact header bar
                HStack(spacing: 10) {
                    Text(selectedTab.rawValue)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(palette.primaryText)
                    HelpButton(topicID: selectedTab.helpKey, size: 14)

                    Spacer()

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
                        TimelineView(.periodic(from: .now, by: max(2.0, settings.refreshInterval))) { context in
                            let status = TelemetryMath.evaluateFreshness(
                                lastSampleDate: monitor.lastSampleDate,
                                refreshInterval: settings.refreshInterval,
                                isPaused: settings.isPaused,
                                isCalibrating: monitor.snapshot.isCalibrating,
                                now: context.date
                            )
                            let ageSec = monitor.lastSampleDate.map { max(0, Int(context.date.timeIntervalSince($0))) } ?? 0
                            let color: Color = {
                                switch status {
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
                                Text(status == .calibrating
                                     ? "Calibrating..."
                                     : "\(status.rawValue) • \(ageSec)s ago")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(color)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(color.opacity(0.13))
                            .cornerRadius(999)
                            .accessibilityLabel("Data quality \(status.rawValue), last updated \(ageSec) seconds ago")
                        }
                        .id(settings.refreshInterval)
                    }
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
                    case .tips:
                        TipsAndTricksView(palette: palette)
                    case .changes:
                        ChangesView(palette: palette)
                    case .settings:
                        SettingsView(
                            monitor: monitor,
                            settings: settings,
                            palette: palette,
                            onMenuBarToggle: { enabled in
                                menuBarController.setEnabled(enabled)
                            }
                        )
                    case .about:
                        AboutView(monitor: monitor, palette: palette)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(palette.background)
        }
        .onReceive(NotificationCenter.default.publisher(for: .ctSelectAboutTab)) { _ in
            selectedTab = .about
        }
        .onReceive(NotificationCenter.default.publisher(for: .ctSelectTab)) { note in
            if let raw = note.object as? String, let tab = SidebarTab(rawValue: raw) {
                selectedTab = tab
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
                    .foregroundColor(isSelected ? .white : .accentColor)
                    .frame(width: 18)
                Text(tab.rawValue)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? .white : palette.primaryText)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(isSelected ? Color.accentColor : Color.clear)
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
