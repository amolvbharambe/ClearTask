import AppKit
import Foundation
import SwiftUI

enum ProcessCategory: String, CaseIterable, Identifiable {
    case apps = "Apps"
    case background = "Background"
    case system = "System"

    var id: String { rawValue }
}

enum ActivityFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case apps = "Apps"
    case background = "Background"
    case system = "System"

    var id: String { rawValue }
}

enum HealthLevel: String, Comparable {
    case calm = "Calm"
    case busy = "Busy"
    case heavy = "Heavy"

    private var rank: Int {
        switch self {
        case .calm: return 0
        case .busy: return 1
        case .heavy: return 2
        }
    }

    static func < (lhs: HealthLevel, rhs: HealthLevel) -> Bool {
        lhs.rank < rhs.rank
    }
}

enum ProcessSortField: String, CaseIterable, Identifiable {
    case memory = "Active Memory"
    case cpu = "Processor Power"
    case energy = "Power Drain"
    case disk = "Disk Activity"
    case name = "Name (A–Z)"

    var id: String { rawValue }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"
    case amoled = "AMOLED Black"
    case ocean = "Ocean Midnight"
    case forest = "Forest Slate"
    case nord = "Nord Frost"
    case warmPaper = "Warm Paper"
    case plum = "Plum Dusk"
    case highContrast = "High Contrast"

    var id: String { rawValue }
}

enum AccentPreset: String, CaseIterable, Identifiable {
    case blue = "Blue"
    case teal = "Teal"
    case emerald = "Emerald"
    case amber = "Amber"
    case coral = "Coral"
    case purple = "Purple"
    case pink = "Pink"
    case graphite = "Graphite"
    case custom = "Custom"

    var id: String { rawValue }

    var hex: String {
        switch self {
        case .blue: return "#2563EB"
        case .teal: return "#0D9488"
        case .emerald: return "#16A34A"
        case .amber: return "#D97706"
        case .coral: return "#E14D43"
        case .purple: return "#7C3AED"
        case .pink: return "#DB2777"
        case .graphite: return "#64748B"
        case .custom: return "#2563EB"
        }
    }
}

enum MemoryUnitMode: String, CaseIterable, Identifiable {
    case auto = "Auto"
    case gigabytes = "GB"
    case megabytes = "MB"

    var id: String { rawValue }
}

enum SidebarTab: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case apps = "Apps & Tasks"
    case advisor = "Advisor"
    case charts = "Live Charts"
    case startup = "Startup Items"
    case diagnostics = "Diagnostics"
    case alerts = "Alerts"
    case privacy = "Privacy & Trust"
    case guide = "User Guide"
    case tips = "Tips & Tricks"
    case changes = "Recent Changes"
    case settings = "Settings"
    case about = "About"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .overview: return "heart.text.square.fill"
        case .apps: return "square.grid.2x2.fill"
        case .advisor: return "sparkles"
        case .charts: return "chart.xyaxis.line"
        case .startup: return "bolt.badge.clock.fill"
        case .diagnostics: return "stethoscope"
        case .alerts: return "bell.badge.fill"
        case .privacy: return "lock.shield.fill"
        case .guide: return "book.closed.fill"
        case .tips: return "lightbulb.fill"
        case .changes: return "clock.arrow.circlepath"
        case .settings: return "gearshape.fill"
        case .about: return "info.circle.fill"
        }
    }

    var helpKey: String {
        switch self {
        case .overview: return "nav.overview"
        case .apps: return "nav.apps"
        case .advisor: return "nav.advisor"
        case .charts: return "nav.charts"
        case .startup: return "nav.startup"
        case .diagnostics: return "nav.diagnostics"
        case .alerts: return "nav.alerts"
        case .privacy: return "nav.privacy"
        case .guide: return "nav.guide"
        case .tips: return "nav.tips"
        case .changes: return "nav.changes"
        case .settings: return "nav.settings"
        case .about: return "nav.about"
        }
    }
}

struct ProcessEntry: Identifiable, Hashable {
    var id: Int32 { pid }
    let pid: Int32
    let ppid: Int32
    let uid: UInt32
    let name: String
    let displayName: String
    let groupKey: String
    let bundleId: String?
    let executablePath: String
    let bundleURL: URL?
    let category: ProcessCategory
    let cpuPercent: Double
    let memoryBytes: UInt64
    let diskReadBytesPerSec: Double
    let diskWriteBytesPerSec: Double
    let threads: Int
    let wakeupsPerSec: Double
    let energyScore: Double
    let isProtectedSystem: Bool
    let isCurrentUser: Bool
    let isOwnedByRoot: Bool
    let isRegularGUIApp: Bool
    let plainExplanation: String
    let elapsedSeconds: TimeInterval
    let startTimeSec: UInt64
    let startTimeUSec: UInt64

    var totalDiskBytesPerSec: Double {
        diskReadBytesPerSec + diskWriteBytesPerSec
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(pid)
    }

    static func == (lhs: ProcessEntry, rhs: ProcessEntry) -> Bool {
        lhs.pid == rhs.pid &&
        lhs.cpuPercent == rhs.cpuPercent &&
        lhs.memoryBytes == rhs.memoryBytes &&
        lhs.threads == rhs.threads
    }
}

struct GroupedAppEntry: Identifiable {
    let id: String
    let displayName: String
    let primaryPID: Int32
    let bundleId: String?
    let bundleURL: URL?
    let executablePath: String
    let category: ProcessCategory
    let processes: [ProcessEntry]
    let totalCPUPercent: Double
    let totalMemoryBytes: UInt64
    let totalDiskBytesPerSec: Double
    let totalEnergyScore: Double
    let totalThreads: Int
    let isProtectedSystem: Bool
    let isCurrentUser: Bool
    let isOwnedByRoot: Bool
    let isRegularGUIApp: Bool
    let plainExplanation: String
    let isGrouped: Bool
    let primaryStartSec: UInt64
    let primaryStartUSec: UInt64
    let primaryRawName: String

    var helperCount: Int {
        max(0, processes.count - 1)
    }

    var primaryProcess: ProcessEntry {
        processes.first(where: { $0.pid == primaryPID }) ?? processes[0]
    }
}

struct SystemSnapshot {
    var timestamp: Date = Date()
    var cpuUserPercent: Double = 0
    var cpuSystemPercent: Double = 0
    var cpuIdlePercent: Double = 100
    var totalCPUPercent: Double = 0
    var coreCount: Int = ProcessInfo.processInfo.processorCount
    var hardwareModel: String = "Mac"
    var memoryActiveBytes: UInt64 = 0
    var memoryWiredBytes: UInt64 = 0
    var memoryCompressedBytes: UInt64 = 0
    var memoryFreeBytes: UInt64 = 0
    var memoryUsedBytes: UInt64 = 0
    var memoryTotalBytes: UInt64 = 1
    var memoryPressure: HealthLevel = .calm
    var swapUsedBytes: UInt64 = 0
    var swapTotalBytes: UInt64 = 0
    var diskReadBytesPerSec: Double = 0
    var diskWriteBytesPerSec: Double = 0
    var netInBytesPerSec: Double = 0
    var netOutBytesPerSec: Double = 0
    var diskFreeBytes: UInt64 = 0
    var diskTotalBytes: UInt64 = 0
    var hasBattery: Bool = false
    var batteryPercent: Int = 100
    var isCharging: Bool = false
    var isOnACPower: Bool = true
    var uptimeSeconds: TimeInterval = 0
    var loadAverage1m: Double = 0
    var thermalState: ProcessInfo.ThermalState = .nominal
    var overallHealth: HealthLevel = .calm
    var healthHeadline: String = "Checking your Mac..."
    var healthDetail: String = "Taking the first calm reading."
    // Release 1.1 reliability & data-quality metadata
    var isCalibrating: Bool = true
    var sampleDurationMs: Double = 0
    var selfCPUPercent: Double = 0
    var selfMemoryBytes: UInt64 = 0
    var unreadableProcessCount: Int = 0
    var pidReuseResetCount: Int = 0
    var activeNetworkInterfaces: [String] = []
    var networkInterfaces: [NetworkInterfaceStats] = []
    var networkSkippedResets: Int = 0
    var livePower: LivePowerReading = LivePowerReading()

    var memoryUsedPercent: Double {
        guard memoryTotalBytes > 0 else { return 0 }
        return min(100, (Double(memoryUsedBytes) / Double(memoryTotalBytes)) * 100.0)
    }

    var diskTotalBytesPerSec: Double {
        diskReadBytesPerSec + diskWriteBytesPerSec
    }

    var diskFreePercent: Double {
        guard diskTotalBytes > 0 else { return 100 }
        return min(100, (Double(diskFreeBytes) / Double(diskTotalBytes)) * 100.0)
    }

    var thermalLabel: String {
        switch thermalState {
        case .nominal: return "Cool (Normal)"
        case .fair: return "Warm (Fair)"
        case .serious: return "Hot (Serious)"
        case .critical: return "Very Hot (Critical)"
        @unknown default: return "Normal"
        }
    }

    var thermalLevel: HealthLevel {
        switch thermalState {
        case .nominal: return .calm
        case .fair: return .busy
        case .serious, .critical: return .heavy
        @unknown default: return .calm
        }
    }
}

struct HistorySample: Identifiable {
    let id = UUID()
    let timestamp: Date
    let cpuUser: Double
    let cpuSystem: Double
    let cpuTotal: Double
    let memoryUsedPercent: Double
    let swapUsedMB: Double
    let diskReadKBps: Double
    let diskWriteKBps: Double
    let netInKBps: Double
    let netOutKBps: Double
    let systemPowerWatts: Double?
}

struct StartupItem: Identifiable {
    enum Scope: String, CaseIterable, Identifiable {
        case user = "My Account"
        case allUsers = "All Users"
        case systemDaemon = "System Daemon"
        var id: String { rawValue }
    }

    let id: String
    let label: String
    let displayName: String
    let path: String
    let scope: Scope
    let runAtLoad: Bool
    let keepAlive: Bool
    let isDisabledFlag: Bool
    let programSummary: String
    let plainExplanation: String
}

struct AlertRecord: Identifiable {
    let id = UUID()
    let timestamp: Date
    let title: String
    let message: String
    let level: HealthLevel
}

struct AdvisorFinding: Identifiable {
    let id = UUID()
    let title: String
    let level: HealthLevel
    let explanation: String
    let suggestion: String
    let relatedAppName: String?
    let helpKey: String
}

final class AppSettings: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var refreshInterval: Double {
        didSet { defaults.set(refreshInterval, forKey: Keys.refreshInterval) }
    }
    @Published var isPaused: Bool = false
    @Published var lowPowerMode: Bool {
        didSet { defaults.set(lowPowerMode, forKey: Keys.lowPowerMode) }
    }
    @Published var theme: AppTheme {
        didSet { defaults.set(theme.rawValue, forKey: Keys.theme) }
    }
    @Published var accentPreset: AccentPreset {
        didSet { defaults.set(accentPreset.rawValue, forKey: Keys.accentPreset) }
    }
    @Published var useCustomPalette: Bool {
        didSet { defaults.set(useCustomPalette, forKey: Keys.useCustomPalette) }
    }
    @Published var customPalette: CustomPaletteConfig {
        didSet {
            if let data = customPalette.encode() {
                defaults.set(data, forKey: Keys.customPalette)
            }
        }
    }
    @Published var ecoModeEnabled: Bool {
        didSet { defaults.set(ecoModeEnabled, forKey: Keys.ecoModeEnabled) }
    }
    @Published var livePowerSourceMode: LivePowerSourceMode {
        didSet { defaults.set(livePowerSourceMode.rawValue, forKey: Keys.livePowerSourceMode) }
    }
    @Published var autoSlowWhenHiddenOrLowBattery: Bool {
        didSet { defaults.set(autoSlowWhenHiddenOrLowBattery, forKey: Keys.autoSlowWhenHiddenOrLowBattery) }
    }
    @Published var startMenuBarOnly: Bool {
        didSet { defaults.set(startMenuBarOnly, forKey: Keys.startMenuBarOnly) }
    }
    @Published var savedPalettes: [SavedPalettePreset] {
        didSet {
            if let data = ThemeMath.encodePresets(savedPalettes) {
                defaults.set(data, forKey: Keys.savedPalettes)
            }
        }
    }
    @Published var showMenuBarMonitor: Bool {
        didSet { defaults.set(showMenuBarMonitor, forKey: Keys.showMenuBarMonitor) }
    }
    @Published var hideSystemByDefault: Bool {
        didSet { defaults.set(hideSystemByDefault, forKey: Keys.hideSystemByDefault) }
    }
    @Published var groupAppsByDefault: Bool {
        didSet { defaults.set(groupAppsByDefault, forKey: Keys.groupAppsByDefault) }
    }
    @Published var showTechnicalLabels: Bool {
        didSet { defaults.set(showTechnicalLabels, forKey: Keys.showTechnicalLabels) }
    }
    @Published var memoryUnitMode: MemoryUnitMode {
        didSet { defaults.set(memoryUnitMode.rawValue, forKey: Keys.memoryUnitMode) }
    }
    @Published var alertsEnabled: Bool {
        didSet { defaults.set(alertsEnabled, forKey: Keys.alertsEnabled) }
    }
    @Published var cpuAlertThreshold: Double {
        didSet { defaults.set(cpuAlertThreshold, forKey: Keys.cpuAlertThreshold) }
    }
    @Published var memoryAlertThreshold: Double {
        didSet { defaults.set(memoryAlertThreshold, forKey: Keys.memoryAlertThreshold) }
    }
    @Published var alertCooldownMinutes: Int {
        didSet { defaults.set(alertCooldownMinutes, forKey: Keys.alertCooldownMinutes) }
    }
    @Published var quietHoursEnabled: Bool {
        didSet { defaults.set(quietHoursEnabled, forKey: Keys.quietHoursEnabled) }
    }
    @Published var quietStartDate: Date {
        didSet {
            let comps = Calendar.current.dateComponents([.hour, .minute], from: quietStartDate)
            defaults.set(comps.hour ?? 22, forKey: Keys.quietStartHour)
            defaults.set(comps.minute ?? 0, forKey: Keys.quietStartMinute)
        }
    }
    @Published var quietEndDate: Date {
        didSet {
            let comps = Calendar.current.dateComponents([.hour, .minute], from: quietEndDate)
            defaults.set(comps.hour ?? 7, forKey: Keys.quietEndHour)
            defaults.set(comps.minute ?? 0, forKey: Keys.quietEndMinute)
        }
    }
    @Published var dailyReminderEnabled: Bool {
        didSet { defaults.set(dailyReminderEnabled, forKey: Keys.dailyReminderEnabled) }
    }
    @Published var dailyReminderDate: Date {
        didSet {
            let comps = Calendar.current.dateComponents([.hour, .minute], from: dailyReminderDate)
            defaults.set(comps.hour ?? 10, forKey: Keys.dailyReminderHour)
            defaults.set(comps.minute ?? 0, forKey: Keys.dailyReminderMinute)
        }
    }
    @Published var largerTextMode: Bool {
        didSet { defaults.set(largerTextMode, forKey: Keys.largerTextMode) }
    }
    @Published var dashboardLayout: DashboardLayout {
        didSet {
            if let data = dashboardLayout.encode() {
                defaults.set(data, forKey: Keys.dashboardLayout)
            }
        }
    }
    @Published var persist7DayTrends: Bool {
        didSet { defaults.set(persist7DayTrends, forKey: Keys.persist7DayTrends) }
    }

    private enum Keys {
        static let refreshInterval = "ct.refreshInterval"
        static let lowPowerMode = "ct.lowPowerMode"
        static let theme = "ct.theme"
        static let accentPreset = "ct.accentPreset"
        static let useCustomPalette = "ct.useCustomPalette"
        static let customPalette = "ct.customPalette"
        static let ecoModeEnabled = "ct.ecoModeEnabled"
        static let livePowerSourceMode = "ct.livePowerSourceMode"
        static let autoSlowWhenHiddenOrLowBattery = "ct.autoSlowWhenHiddenOrLowBattery"
        static let startMenuBarOnly = "ct.startMenuBarOnly"
        static let savedPalettes = "ct.savedPalettes"
        static let showMenuBarMonitor = "ct.showMenuBarMonitor"
        static let hideSystemByDefault = "ct.hideSystemByDefault"
        static let groupAppsByDefault = "ct.groupAppsByDefault"
        static let showTechnicalLabels = "ct.showTechnicalLabels"
        static let memoryUnitMode = "ct.memoryUnitMode"
        static let alertsEnabled = "ct.alertsEnabled"
        static let cpuAlertThreshold = "ct.cpuAlertThreshold"
        static let memoryAlertThreshold = "ct.memoryAlertThreshold"
        static let alertCooldownMinutes = "ct.alertCooldownMinutes"
        static let quietHoursEnabled = "ct.quietHoursEnabled"
        static let quietStartHour = "ct.quietStartHour"
        static let quietStartMinute = "ct.quietStartMinute"
        static let quietEndHour = "ct.quietEndHour"
        static let quietEndMinute = "ct.quietEndMinute"
        static let dailyReminderEnabled = "ct.dailyReminderEnabled"
        static let dailyReminderHour = "ct.dailyReminderHour"
        static let dailyReminderMinute = "ct.dailyReminderMinute"
        static let largerTextMode = "ct.largerTextMode"
        static let dashboardLayout = "ct.dashboardLayout"
        static let persist7DayTrends = "ct.persist7DayTrends"
    }

    init() {
        let savedRefresh = defaults.object(forKey: Keys.refreshInterval) as? Double ?? 2.0
        self.refreshInterval = [1.0, 2.0, 5.0].contains(savedRefresh) ? savedRefresh : 2.0
        self.lowPowerMode = defaults.object(forKey: Keys.lowPowerMode) as? Bool ?? false
        let rawTheme = defaults.string(forKey: Keys.theme) ?? AppTheme.system.rawValue
        self.theme = AppTheme(rawValue: rawTheme) ?? .system
        let rawAccent = defaults.string(forKey: Keys.accentPreset) ?? AccentPreset.blue.rawValue
        self.accentPreset = AccentPreset(rawValue: rawAccent) ?? .blue
        self.useCustomPalette = defaults.object(forKey: Keys.useCustomPalette) as? Bool ?? false
        self.customPalette = CustomPaletteConfig.decode(from: defaults.data(forKey: Keys.customPalette))
        self.ecoModeEnabled = defaults.object(forKey: Keys.ecoModeEnabled) as? Bool ?? true
        let rawPowerMode = defaults.string(forKey: Keys.livePowerSourceMode) ?? LivePowerSourceMode.defaultForCurrentArch.rawValue
        self.livePowerSourceMode = LivePowerSourceMode(rawValue: rawPowerMode) ?? LivePowerSourceMode.defaultForCurrentArch
        self.autoSlowWhenHiddenOrLowBattery = defaults.object(forKey: Keys.autoSlowWhenHiddenOrLowBattery) as? Bool ?? true
        self.startMenuBarOnly = defaults.object(forKey: Keys.startMenuBarOnly) as? Bool ?? false
        self.savedPalettes = ThemeMath.decodePresets(from: defaults.data(forKey: Keys.savedPalettes))
        self.showMenuBarMonitor = defaults.object(forKey: Keys.showMenuBarMonitor) as? Bool ?? true
        self.hideSystemByDefault = defaults.object(forKey: Keys.hideSystemByDefault) as? Bool ?? true
        self.groupAppsByDefault = defaults.object(forKey: Keys.groupAppsByDefault) as? Bool ?? true
        self.showTechnicalLabels = defaults.object(forKey: Keys.showTechnicalLabels) as? Bool ?? false
        let rawUnits = defaults.string(forKey: Keys.memoryUnitMode) ?? MemoryUnitMode.auto.rawValue
        self.memoryUnitMode = MemoryUnitMode(rawValue: rawUnits) ?? .auto
        self.alertsEnabled = defaults.object(forKey: Keys.alertsEnabled) as? Bool ?? false
        self.cpuAlertThreshold = defaults.object(forKey: Keys.cpuAlertThreshold) as? Double ?? 85.0
        self.memoryAlertThreshold = defaults.object(forKey: Keys.memoryAlertThreshold) as? Double ?? 88.0
        self.alertCooldownMinutes = defaults.object(forKey: Keys.alertCooldownMinutes) as? Int ?? 10
        self.quietHoursEnabled = defaults.object(forKey: Keys.quietHoursEnabled) as? Bool ?? true

        let qsH = defaults.object(forKey: Keys.quietStartHour) as? Int ?? 22
        let qsM = defaults.object(forKey: Keys.quietStartMinute) as? Int ?? 0
        let qeH = defaults.object(forKey: Keys.quietEndHour) as? Int ?? 7
        let qeM = defaults.object(forKey: Keys.quietEndMinute) as? Int ?? 0
        let drH = defaults.object(forKey: Keys.dailyReminderHour) as? Int ?? 10
        let drM = defaults.object(forKey: Keys.dailyReminderMinute) as? Int ?? 0

        self.quietStartDate = Self.makeTime(hour: qsH, minute: qsM)
        self.quietEndDate = Self.makeTime(hour: qeH, minute: qeM)
        self.dailyReminderEnabled = defaults.object(forKey: Keys.dailyReminderEnabled) as? Bool ?? false
        self.dailyReminderDate = Self.makeTime(hour: drH, minute: drM)
        self.largerTextMode = defaults.object(forKey: Keys.largerTextMode) as? Bool ?? false
        self.dashboardLayout = DashboardLayout.decode(from: defaults.data(forKey: Keys.dashboardLayout))
        self.persist7DayTrends = defaults.object(forKey: Keys.persist7DayTrends) as? Bool ?? false
    }

    static func makeTime(hour: Int, minute: Int) -> Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        return Calendar.current.date(from: comps) ?? Date()
    }

    func resetToDefaults() {
        refreshInterval = 2.0
        isPaused = false
        lowPowerMode = false
        theme = .system
        accentPreset = .blue
        useCustomPalette = false
        customPalette = .empty
        ecoModeEnabled = true
        livePowerSourceMode = LivePowerSourceMode.defaultForCurrentArch
        autoSlowWhenHiddenOrLowBattery = true
        startMenuBarOnly = false
        showMenuBarMonitor = true
        hideSystemByDefault = true
        groupAppsByDefault = true
        showTechnicalLabels = false
        memoryUnitMode = .auto
        alertsEnabled = false
        cpuAlertThreshold = 85.0
        memoryAlertThreshold = 88.0
        alertCooldownMinutes = 10
        quietHoursEnabled = true
        quietStartDate = Self.makeTime(hour: 22, minute: 0)
        quietEndDate = Self.makeTime(hour: 7, minute: 0)
        dailyReminderEnabled = false
        dailyReminderDate = Self.makeTime(hour: 10, minute: 0)
        largerTextMode = false
        dashboardLayout = .defaultLayout
        persist7DayTrends = false
    }

    func isCurrentlyInQuietHours(now: Date = Date()) -> Bool {
        let cal = Calendar.current
        let nowComps = cal.dateComponents([.hour, .minute], from: now)
        let startComps = cal.dateComponents([.hour, .minute], from: quietStartDate)
        let endComps = cal.dateComponents([.hour, .minute], from: quietEndDate)

        let nowMin = (nowComps.hour ?? 0) * 60 + (nowComps.minute ?? 0)
        let startMin = (startComps.hour ?? 22) * 60 + (startComps.minute ?? 0)
        let endMin = (endComps.hour ?? 7) * 60 + (endComps.minute ?? 0)

        return TelemetryMath.isInQuietHours(
            nowMinutes: nowMin,
            startMinutes: startMin,
            endMinutes: endMin,
            enabled: quietHoursEnabled
        )
    }
}
