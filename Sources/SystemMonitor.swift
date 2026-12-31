import AppKit
import Darwin
import Foundation
import IOKit.ps

private struct RunningAppMeta {
    let localizedName: String?
    let bundleId: String?
    let bundleURL: URL?
    let isRegularApp: Bool
}

private struct CachedProcessMeta {
    let identity: ProcessIdentity
    let rawName: String
    let execPath: String
    let bundleURL: URL?
    let bundleId: String?
    let isProtected: Bool
    let isRegularGUI: Bool
    let category: ProcessCategory
    let displayName: String
    let groupKey: String
    let explanation: String
}

enum ProcessActionResult {
    case success(String)
    case needsAdminOrProtected(String)
    case failure(String)
}

final class MonitorStatusState: ObservableObject {
    @Published var overallHealth: HealthLevel = .calm
    @Published var isCalibrating: Bool = true
    @Published var lastSampleDate: Date? = nil
    @Published var lastActionBanner: (message: String, isWarning: Bool)? = nil
    @Published var selfOverheadText: String = "Calibrating..."
    @Published var hardwareModel: String = "Mac"
    @Published var isAutoSlowed: Bool = false
}

final class SystemMonitor: ObservableObject {
    let statusState = MonitorStatusState()
    @Published var snapshot = SystemSnapshot()
    @Published var processes: [ProcessEntry] = []
    @Published var groupedApps: [GroupedAppEntry] = []
    @Published var history: [HistorySample] = []
    @Published var timelineLive2m: [TimelinePoint] = []
    @Published var timelineMin15: [TimelinePoint] = []
    @Published var timelineHour1: [TimelinePoint] = []
    @Published var timelineHour24: [TimelinePoint] = []
    @Published var recordingElapsedSeconds: TimeInterval = 0
    @Published var healthScoreReport = HealthScoreReport()
    @Published var baselineComparison = BaselineComparison(
        hasBaseline: false,
        baselineSampleCount: 0,
        baselineCPUPercent: 0,
        currentCPUPercent: 0,
        baselineMemoryPercent: 0,
        currentMemoryPercent: 0,
        baselineDiskKBps: 0,
        currentDiskKBps: 0,
        headline: "Building your baseline...",
        explanation: "Collecting readings so ClearTask can spot what changed.",
        recommendation: "No action needed yet."
    )
    @Published var appProfiles: [String: AppBehaviorProfile] = [:]
    @Published var rootCauses: [RootCauseAssessment] = []
    @Published var advisorFindings: [AdvisorFinding] = []
    @Published var startupItems: [StartupItem] = []
    @Published var lastActionBanner: (message: String, isWarning: Bool)? = nil
    @Published var lastSampleDate: Date? = nil
    @Published var activeVerification: VerificationSnapshotData? = nil
    @Published var verificationEvaluation: VerificationEvaluation? = nil
    @Published var worstMoments: [StressMoment] = []
    @Published var sleepEvents: [SleepDrainEvent] = []
    @Published var externalDrives: [ExternalDriveInfo] = []
    @Published var mountedVolumes: [ExternalDriveInfo] = []
    @Published var savedTrendBytes: UInt64 = 0
    @Published var actionAuditLog: [ActionAuditEntry] = []

    private let maxHistoryCount = 60
    private let sampleQueue = DispatchQueue(label: "com.amolvbharambe.cleartask.monitor", qos: .utility)
    private var timer: Timer?
    private weak var settings: AppSettings?
    private weak var alertManager: AlertManager?
    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var launchObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?
    private var runningAppCache: [Int32: RunningAppMeta] = [:]
    private var hasPrimedRunningApps = false
    private var sleepStartState: (date: Date, batteryPercent: Int, wasOnAC: Bool)?
    private var lastTrendSaveDate: Date = .distantPast
    private var lastOverheadUpdateDate: Date = .distantPast
    private var activeTimerInterval: TimeInterval = 0
    private var lastLowBatteryFlag: Bool = false

    // Previous counters & intelligence rolling state accessed only on sampleQueue
    private var prevCPUTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?
    private var prevProcSamples: [Int32: ProcessDeltaState] = [:]
    private var staticMetaCache: [Int32: CachedProcessMeta] = [:]
    private var lastDiskSpaceRead: (mono: TimeInterval, free: UInt64, total: UInt64)?
    private var lastBatteryRead: (mono: TimeInterval, hasBattery: Bool, percent: Int, isCharging: Bool, isOnAC: Bool)?
    private var lastLivePowerRead: (mono: TimeInterval, power: LivePowerReading)?
    private var chipPowerReader: IOReportPowerReader?
    private var smcPowerReader: SMCPowerReader?
    private var lastVolumesScanMono: TimeInterval = -100
    private var prevNetByInterface: [String: NetworkCounters] = [:]
    private var prevNetTimestamp: TimeInterval?
    private let historyBuffer = MultiRangeHistoryBuffer()
    private var appProfileMap: [String: AppBehaviorProfile] = [:]
    private var worstMomentLog: [StressMoment] = []
    private var lastHealthScore: Int? = nil
    private var hasCompletedCalibrationTick = false
    private var isSampling = false

    private let hardwareModel: String
    private let totalPhysicalMemory: UInt64
    private let coreCount: Int
    private let currentUID: UInt32
    private let ownPID: Int32
    private var timebaseNumer: UInt64 = 1
    private var timebaseDenom: UInt64 = 1

    init() {
        self.hardwareModel = Self.readSysctlString("hw.model") ?? "Mac"
        self.totalPhysicalMemory = Self.readSysctlUInt64("hw.memsize") ?? ProcessInfo.processInfo.physicalMemory
        self.coreCount = max(1, ProcessInfo.processInfo.processorCount)
        self.currentUID = getuid()
        self.ownPID = getpid()

        var tb = mach_timebase_info_data_t()
        if mach_timebase_info(&tb) == KERN_SUCCESS, tb.denom != 0 {
            self.timebaseNumer = UInt64(tb.numer)
            self.timebaseDenom = UInt64(tb.denom)
        }
        statusState.hardwareModel = self.hardwareModel
        installSleepWakeObservers()
    }

    deinit {
        timer?.invalidate()
        let nc = NSWorkspace.shared.notificationCenter
        if let s = sleepObserver { nc.removeObserver(s) }
        if let w = wakeObserver { nc.removeObserver(w) }
        if let l = launchObserver { nc.removeObserver(l) }
        if let t = terminateObserver { nc.removeObserver(t) }
    }

    private func installSleepWakeObservers() {
        let nc = NSWorkspace.shared.notificationCenter
        sleepObserver = nc.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            let power = Self.readBatteryStatus()
            if power.hasBattery {
                self.sleepStartState = (Date(), power.percent, power.isOnAC)
            }
        }
        wakeObserver = nc.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            self.resetChipPowerBaseline()
            guard let start = self.sleepStartState else { return }
            self.sleepStartState = nil
            let power = Self.readBatteryStatus()
            if let event = InsightsEngine.evaluateSleepDrain(
                sleptAt: start.date,
                wokeAt: Date(),
                startPercent: start.batteryPercent,
                wakePercent: power.percent,
                wasPluggedInAtSleep: start.wasOnAC
            ) {
                self.sleepEvents.insert(event, at: 0)
                if self.sleepEvents.count > 10 {
                    self.sleepEvents.removeLast(self.sleepEvents.count - 10)
                }
            }
        }
        launchObserver = nc.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self,
                  let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.processIdentifier > 0 else { return }
            self.runningAppCache[app.processIdentifier] = RunningAppMeta(
                localizedName: app.localizedName,
                bundleId: app.bundleIdentifier,
                bundleURL: app.bundleURL,
                isRegularApp: app.activationPolicy == .regular
            )
        }
        terminateObserver = nc.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self,
                  let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            self.runningAppCache.removeValue(forKey: app.processIdentifier)
        }
    }

    private func rebuildRunningAppCache() {
        var map: [Int32: RunningAppMeta] = [:]
        for app in NSWorkspace.shared.runningApplications {
            let pid = app.processIdentifier
            if pid > 0 {
                map[pid] = RunningAppMeta(
                    localizedName: app.localizedName,
                    bundleId: app.bundleIdentifier,
                    bundleURL: app.bundleURL,
                    isRegularApp: app.activationPolicy == .regular
                )
            }
        }
        runningAppCache = map
        hasPrimedRunningApps = true
    }

    func attach(settings: AppSettings, alertManager: AlertManager) {
        self.settings = settings
        self.alertManager = alertManager
        if settings.persist7DayTrends {
            loadPersistedTrends()
        }
        refreshExternalDrives()
        restartTimer()
        refreshNow()
        refreshStartupItems()
    }

    func refreshExternalDrives() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let all = ExternalDriveMonitor.scanAllMountedVolumes()
            let ext = all.filter { !$0.isInternal || $0.isRemovable }
            DispatchQueue.main.async {
                self?.mountedVolumes = all
                self?.externalDrives = ext
            }
        }
    }

    func loadPersistedTrends() {
        sampleQueue.async { [weak self] in
            let loaded = TrendPersistence.load()
            let timeline = loaded.map { p in
                TimelinePoint(
                    timestamp: p.timestamp,
                    cpuUser: p.cpuUser,
                    cpuSystem: p.cpuSystem,
                    cpuTotal: p.cpuTotal,
                    memoryUsedPercent: p.memoryUsedPercent,
                    swapUsedMB: p.swapUsedMB,
                    diskReadKBps: p.diskReadKBps,
                    diskWriteKBps: p.diskWriteKBps,
                    netInKBps: p.netInKBps,
                    netOutKBps: p.netOutKBps
                )
            }
            self?.historyBuffer.preloadHour24(timeline)
            let bytes = TrendPersistence.fileSizeBytes()
            DispatchQueue.main.async {
                self?.savedTrendBytes = bytes
                if !timeline.isEmpty {
                    self?.timelineHour24 = timeline.suffix(HistoryRange.hour24.maxSamples).map { $0 }
                }
            }
        }
    }

    func deleteSavedTrends() {
        TrendPersistence.delete()
        savedTrendBytes = 0
    }

    private static func isAnyMainWindowVisible() -> Bool {
        if NSApp.isHidden { return false }
        return NSApp.windows.contains { $0.canBecomeMain && $0.isVisible && !$0.isMiniaturized }
    }

    private func desiredTimerInterval(for settings: AppSettings) -> (interval: TimeInterval, autoSlowed: Bool) {
        let base = max(1.0, settings.refreshInterval)
        let effective = TelemetryMath.effectiveRefreshInterval(
            baseInterval: base,
            autoSlowEnabled: settings.autoSlowWhenHiddenOrLowBattery,
            alertsEnabled: settings.alertsEnabled,
            windowVisible: Self.isAnyMainWindowVisible(),
            lowBattery: lastLowBatteryFlag
        )
        return (effective, effective > base)
    }

    func restartTimer() {
        timer?.invalidate()
        timer = nil
        activeTimerInterval = 0
        guard let settings = settings else { return }
        guard !settings.isPaused else {
            if statusState.isAutoSlowed { statusState.isAutoSlowed = false }
            return
        }
        let target = desiredTimerInterval(for: settings)
        activeTimerInterval = target.interval
        if statusState.isAutoSlowed != target.autoSlowed {
            statusState.isAutoSlowed = target.autoSlowed
        }
        let newTimer = Timer(timeInterval: target.interval, repeats: true) { [weak self] _ in
            guard let self = self, let s = self.settings, !s.isPaused else { return }
            let next = self.desiredTimerInterval(for: s)
            if next.interval != self.activeTimerInterval {
                self.restartTimer()
            }
            self.refreshNow()
        }
        RunLoop.main.add(newTimer, forMode: .common)
        self.timer = newTimer
    }

    func clearHistory() {
        history.removeAll()
        timelineLive2m.removeAll()
        timelineMin15.removeAll()
        timelineHour1.removeAll()
        timelineHour24.removeAll()
        recordingElapsedSeconds = 0
        sampleQueue.async { [weak self] in
            self?.historyBuffer.clear()
        }
    }

    func timelinePoints(for range: HistoryRange) -> [TimelinePoint] {
        switch range {
        case .live2m: return timelineLive2m
        case .min15: return timelineMin15
        case .hour1: return timelineHour1
        case .hour24: return timelineHour24
        }
    }

    func dismissVerification() {
        activeVerification = nil
        verificationEvaluation = nil
    }

    private func startVerification(appName: String, actionLabel: String) {
        let session = VerificationSnapshotData(
            targetAppName: appName,
            actionLabel: actionLabel,
            startedAt: Date(),
            watchDurationSeconds: 90,
            beforeCPUPercent: snapshot.totalCPUPercent,
            beforeMemoryPercent: snapshot.memoryUsedPercent,
            beforePressureRank: Self.rank(for: snapshot.memoryPressure),
            beforeSwapBytes: snapshot.swapUsedBytes
        )
        activeVerification = session
        verificationEvaluation = IntelligenceEngine.evaluateVerification(
            session: session,
            currentCPU: snapshot.totalCPUPercent,
            currentMemoryPercent: snapshot.memoryUsedPercent,
            currentPressureRank: Self.rank(for: snapshot.memoryPressure),
            now: Date()
        )
    }

    private static func rank(for level: HealthLevel) -> Int {
        switch level {
        case .calm: return 0
        case .busy: return 1
        case .heavy: return 2
        }
    }

    func refreshStartupItems() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let items = StartupScanner.scanAll()
            DispatchQueue.main.async {
                self?.startupItems = items
            }
        }
    }

    func resetChipPowerBaseline() {
        sampleQueue.async { [weak self] in
            self?.chipPowerReader?.resetBaseline()
        }
    }

    func refreshNow(forceFreshSensors: Bool = false) {
        guard !isSampling else { return }
        isSampling = true

        // Snapshot NSRunningApplication via event-driven cache in Eco mode (avoids ~160ms/3s main-thread LaunchServices IPC)
        let useEco = settings?.ecoModeEnabled ?? true
        let powerMode = settings?.livePowerSourceMode ?? LivePowerSourceMode.defaultForCurrentArch
        if !useEco || forceFreshSensors || !hasPrimedRunningApps {
            rebuildRunningAppCache()
        }
        let runningMap = runningAppCache
        let thermalState = ProcessInfo.processInfo.thermalState
        let currentExternalDrives = externalDrives

        sampleQueue.async { [weak self] in
            guard let self = self else { return }
            autoreleasepool {
            let scanStartMono = ProcessInfo.processInfo.systemUptime
            let now = Date()
            let nowMono = scanStartMono
            let isCalibratingTick = !self.hasCompletedCalibrationTick

            var snap = SystemSnapshot()
            snap.timestamp = now
            snap.coreCount = self.coreCount
            snap.hardwareModel = self.hardwareModel
            snap.memoryTotalBytes = self.totalPhysicalMemory
            snap.thermalState = thermalState
            snap.isCalibrating = isCalibratingTick

            // 1. CPU & Memory (host_statistics64)
            let host = mach_host_self()
            defer { mach_port_deallocate(mach_task_self_, host) }

            let cpuResult = self.readCPUUsage(host: host)
            snap.cpuUserPercent = cpuResult.user
            snap.cpuSystemPercent = cpuResult.system
            snap.cpuIdlePercent = cpuResult.idle
            snap.totalCPUPercent = min(100, cpuResult.user + cpuResult.system)

            let memResult = self.readMemoryStats(host: host, totalBytes: self.totalPhysicalMemory)
            snap.memoryActiveBytes = memResult.active
            snap.memoryWiredBytes = memResult.wired
            snap.memoryCompressedBytes = memResult.compressed
            snap.memoryFreeBytes = memResult.free
            snap.memoryUsedBytes = memResult.used
            snap.memoryPressure = memResult.pressure

            // 2. Swap, Load Avg, Uptime
            let swap = Self.readSwapUsage()
            snap.swapUsedBytes = swap.used
            snap.swapTotalBytes = swap.total
            snap.loadAverage1m = Self.readLoadAverage1m()
            snap.uptimeSeconds = Self.readSystemUptimeSeconds()

            // 3. Disk Free Space (APFS-friendly; Eco mode caches 10s unless manual Refresh)
            let diskSpace: (free: UInt64, total: UInt64)
            if useEco, !forceFreshSensors, let cached = self.lastDiskSpaceRead, (nowMono - cached.mono) < 10.0 {
                diskSpace = (cached.free, cached.total)
            } else {
                let fresh = Self.readRootDiskSpace()
                self.lastDiskSpaceRead = (nowMono, fresh.free, fresh.total)
                diskSpace = fresh
            }
            snap.diskFreeBytes = diskSpace.free
            snap.diskTotalBytes = diskSpace.total

            // 4. Battery & Power (Eco mode caches 10s unless manual Refresh)
            let power: (hasBattery: Bool, percent: Int, isCharging: Bool, isOnAC: Bool)
            if useEco, !forceFreshSensors, let cached = self.lastBatteryRead, (nowMono - cached.mono) < 10.0 {
                power = (cached.hasBattery, cached.percent, cached.isCharging, cached.isOnAC)
            } else {
                let fresh = Self.readBatteryStatus()
                self.lastBatteryRead = (nowMono, fresh.hasBattery, fresh.percent, fresh.isCharging, fresh.isOnAC)
                power = fresh
            }
            snap.hasBattery = power.hasBattery
            snap.batteryPercent = power.percent
            snap.isCharging = power.isCharging
            snap.isOnACPower = power.isOnAC

            // 4b. Live Hardware Power (W) via AppleSmartBattery (zero sudo; <0.3ms read so avoid extra 4s lag on top of macOS's ~60s SMC cadence)
            let powerCacheTTL: TimeInterval = 0.8
            var livePower: LivePowerReading
            if useEco, !forceFreshSensors, let cached = self.lastLivePowerRead, (nowMono - cached.mono) < powerCacheTTL {
                livePower = cached.power
            } else {
                let freshPower = BatteryReader.readLivePower()
                self.lastLivePowerRead = (nowMono, freshPower)
                livePower = freshPower
            }
            // 4b-ii. Live 1s AppleSMC System Power (PSTR/PDTR — zero sudo, zero entitlement) & optional IOReport Chip Power
            if powerMode == .liveSystem || powerMode == .liveChip {
                let smcReader = self.smcPowerReader ?? SMCPowerReader()
                self.smcPowerReader = smcReader
                livePower.smcPower = smcReader.read(now: now)
            } else {
                livePower.smcPower = nil
            }
            if powerMode == .liveChip {
                let reader = self.chipPowerReader ?? IOReportPowerReader()
                self.chipPowerReader = reader
                let chipResult = reader.sample(nowMonotonic: nowMono, now: now)
                livePower.chipPower = chipResult.reading
                livePower.chipPowerStatusNote = chipResult.statusNote
            } else {
                self.chipPowerReader?.resetBaseline()
                livePower.chipPower = nil
                livePower.chipPowerStatusNote = powerMode == .liveSystem
                    ? (livePower.smcPower?.isAvailable == true ? "Live System (AppleSMC PSTR • 1s)" : "AppleSMC unavailable — showing AppleSmartBattery (~60s AC)")
                    : "Standard AppleSmartBattery mode (~60s batch on AC)"
            }
            snap.livePower = livePower
            if snap.hasBattery && livePower.isAvailable {
                snap.isOnACPower = livePower.isExternalConnected
                snap.isCharging = livePower.isCharging
            }

            // 4c. Refresh mounted disks list periodically (every 15s in Eco, or on manual Refresh)
            var refreshedVolumes: [ExternalDriveInfo]? = nil
            if forceFreshSensors || (nowMono - self.lastVolumesScanMono) >= 15.0 {
                self.lastVolumesScanMono = nowMono
                refreshedVolumes = ExternalDriveMonitor.scanAllMountedVolumes()
            }

            // 5. Network I/O (per-interface safeguard against Wi-Fi/Ethernet switching & VPN double-counting)
            let net = self.readNetworkThroughput(nowMono: nowMono)
            snap.netInBytesPerSec = net.inRate
            snap.netOutBytesPerSec = net.outRate
            snap.activeNetworkInterfaces = net.interfaces
            snap.networkInterfaces = net.interfaceStats
            snap.networkSkippedResets = net.skippedResets

            // 6. Processes + per-process Disk I/O, Energy & PID-reuse safeguard
            let procData = self.readProcesses(nowMono: nowMono, runningMap: runningMap)
            let procs = procData.entries
            snap.diskReadBytesPerSec = procData.totalDiskReadRate
            snap.diskWriteBytesPerSec = procData.totalDiskWriteRate
            snap.unreadableProcessCount = procData.unreadableCount
            snap.pidReuseResetCount = procData.pidReuseResets
            snap.selfCPUPercent = procData.selfCPU
            snap.selfMemoryBytes = procData.selfMemory

            // 7. Grouped Apps
            let grouped = Self.buildGroupedApps(from: procs)

            // 8. History sample + Intelligence updates (skip initial calibration tick to avoid fake 0% start)
            let pressureRank = Self.rank(for: snap.memoryPressure)
            let thermalRank = Self.rank(for: snap.thermalLevel)
            let topApp = grouped.first(where: { $0.category == .apps }) ?? grouped.first

            var maybeSample: HistorySample? = nil
            if !isCalibratingTick {
                let point = TimelinePoint(
                    timestamp: now,
                    cpuUser: snap.cpuUserPercent,
                    cpuSystem: snap.cpuSystemPercent,
                    cpuTotal: snap.totalCPUPercent,
                    memoryUsedPercent: snap.memoryUsedPercent,
                    swapUsedMB: Double(snap.swapUsedBytes) / 1_048_576.0,
                    diskReadKBps: snap.diskReadBytesPerSec / 1024.0,
                    diskWriteKBps: snap.diskWriteBytesPerSec / 1024.0,
                    netInKBps: snap.netInBytesPerSec / 1024.0,
                    netOutKBps: snap.netOutBytesPerSec / 1024.0,
                    systemPowerWatts: snap.livePower.displayPrimaryWatts(mode: powerMode)
                )
                self.historyBuffer.append(point)
                maybeSample = HistorySample(
                    timestamp: now,
                    cpuUser: point.cpuUser,
                    cpuSystem: point.cpuSystem,
                    cpuTotal: point.cpuTotal,
                    memoryUsedPercent: point.memoryUsedPercent,
                    swapUsedMB: point.swapUsedMB,
                    diskReadKBps: point.diskReadKBps,
                    diskWriteKBps: point.diskWriteKBps,
                    netInKBps: point.netInKBps,
                    netOutKBps: point.netOutKBps,
                    systemPowerWatts: point.systemPowerWatts
                )

                // Update rolling per-app behavior profiles
                var activeKeys = Set<String>()
                for g in grouped {
                    activeKeys.insert(g.id)
                    let totalWakeups = g.processes.reduce(0.0) { $0 + $1.wakeupsPerSec }
                    let maxRuntime = g.processes.map { $0.elapsedSeconds }.max() ?? 0
                    let updated = IntelligenceEngine.updateAppProfile(
                        existing: self.appProfileMap[g.id],
                        groupKey: g.id,
                        displayName: g.displayName,
                        cpuPercent: g.totalCPUPercent,
                        memoryBytes: g.totalMemoryBytes,
                        energyScore: g.totalEnergyScore,
                        helperCount: g.helperCount,
                        memoryPressureRank: pressureRank,
                        now: now,
                        diskBytesPerSec: g.totalDiskBytesPerSec,
                        wakeupsPerSec: totalWakeups,
                        runtimeSeconds: maxRuntime
                    )
                    self.appProfileMap[g.id] = updated
                }
                // Keep profile cache bounded (prune apps not seen in > 30 min)
                if self.appProfileMap.count > 250 {
                    let cutoff = now.addingTimeInterval(-1800)
                    self.appProfileMap = self.appProfileMap.filter { activeKeys.contains($0.key) || $0.value.lastSeen >= cutoff }
                }
            }

            // 9. Transparent 0–100 Health Score + verdict
            let scoreReport = IntelligenceEngine.computeHealthScore(
                input: HealthScoreInput(
                    isCalibrating: isCalibratingTick,
                    totalCPUPercent: snap.totalCPUPercent,
                    memoryPressureRank: pressureRank,
                    memoryUsedPercent: snap.memoryUsedPercent,
                    swapUsedBytes: snap.swapUsedBytes,
                    diskFreeBytes: snap.diskFreeBytes,
                    thermalRank: thermalRank,
                    hasBattery: snap.hasBattery,
                    isOnACPower: snap.isOnACPower,
                    batteryPercent: snap.batteryPercent,
                    uptimeSeconds: snap.uptimeSeconds,
                    topAppName: topApp?.displayName,
                    previousScore: self.lastHealthScore,
                    diskDataAvailable: snap.diskTotalBytes > 0,
                    unreadableProcessCount: snap.unreadableProcessCount
                )
            )
            if !isCalibratingTick {
                self.lastHealthScore = scoreReport.overallScore
                snap.overallHealth = scoreReport.statusRank == 2 ? .heavy : (scoreReport.statusRank == 1 ? .busy : .calm)
                snap.healthHeadline = scoreReport.headline
                snap.healthDetail = scoreReport.explanation

                let candidate = StressMoment(
                    timestamp: now,
                    score: scoreReport.overallScore,
                    verdict: scoreReport.verdictLabel,
                    cpuPercent: snap.totalCPUPercent,
                    memoryPressureLabel: snap.memoryPressure.rawValue,
                    thermalLabel: snap.thermalLabel,
                    topAppName: topApp?.displayName,
                    summary: scoreReport.explanation
                )
                self.worstMomentLog = InsightsEngine.recordStressMoment(
                    existing: self.worstMomentLog,
                    candidate: candidate
                )
            } else {
                snap.overallHealth = .calm
                snap.healthHeadline = "Calibrating live readings..."
                snap.healthDetail = "Collecting the first baseline sample so CPU, Disk, Network, and Health Score are accurate."
            }

            // 10. Baseline "What's Changed?" + Root Causes + Advisor findings
            let baseline = IntelligenceEngine.buildBaselineComparison(
                points: self.historyBuffer.live2m,
                currentCPU: snap.totalCPUPercent,
                currentMemoryPercent: snap.memoryUsedPercent,
                currentDiskKBps: snap.diskTotalBytesPerSec / 1024.0,
                topAppName: topApp?.displayName
            )
            let activeExternalDrives = refreshedVolumes?.filter { !$0.isInternal || $0.isRemovable } ?? currentExternalDrives
            let rootCauses = Self.buildRootCauses(snapshot: snap, grouped: grouped, profiles: self.appProfileMap, externalDrives: activeExternalDrives)
            let findings = Self.buildAdvisorFindings(snapshot: snap, grouped: grouped, externalDrives: activeExternalDrives)

            let snapLive2m = self.historyBuffer.live2m
            let snapMin15 = self.historyBuffer.min15
            let snapHour1 = self.historyBuffer.hour1
            let snapHour24 = self.historyBuffer.hour24
            let snapElapsed = self.historyBuffer.recordingElapsedSeconds(now: now)
            let snapProfiles = self.appProfileMap
            let snapWorstMoments = self.worstMomentLog

            // Optional opt-in 7-day persistence (saves at most once every 60s)
            var updatedSavedBytes: UInt64? = nil
            if !isCalibratingTick,
               self.settings?.persist7DayTrends == true,
               now.timeIntervalSince(self.lastTrendSaveDate) >= 60.0 {
                self.lastTrendSaveDate = now
                let persistable = snapHour24.map { p in
                    PersistedTrendPoint(
                        timestamp: p.timestamp,
                        cpuUser: p.cpuUser,
                        cpuSystem: p.cpuSystem,
                        cpuTotal: p.cpuTotal,
                        memoryUsedPercent: p.memoryUsedPercent,
                        swapUsedMB: p.swapUsedMB,
                        diskReadKBps: p.diskReadKBps,
                        diskWriteKBps: p.diskWriteKBps,
                        netInKBps: p.netInKBps,
                        netOutKBps: p.netOutKBps
                    )
                }
                if TrendPersistence.save(persistable, now: now) {
                    updatedSavedBytes = TrendPersistence.fileSizeBytes()
                }
            }

            // Measure ClearTask's own scan time in milliseconds
            snap.sampleDurationMs = max(0, (ProcessInfo.processInfo.systemUptime - scanStartMono) * 1000.0)
            self.hasCompletedCalibrationTick = true

            DispatchQueue.main.async {
                self.lastLowBatteryFlag = snap.hasBattery && !snap.isOnACPower && snap.batteryPercent < 20
                self.snapshot = snap
                self.lastSampleDate = now
                self.statusState.lastSampleDate = now
                if self.statusState.overallHealth != snap.overallHealth {
                    self.statusState.overallHealth = snap.overallHealth
                }
                if self.statusState.isCalibrating != snap.isCalibrating {
                    self.statusState.isCalibrating = snap.isCalibrating
                }
                let shouldUpdateOverhead = !useEco || forceFreshSensors || self.lastOverheadUpdateDate == .distantPast || now.timeIntervalSince(self.lastOverheadUpdateDate) >= 10.0
                if shouldUpdateOverhead {
                    self.lastOverheadUpdateDate = now
                    let text = String(
                        format: "%.1f%% CPU • %@ • %.1f ms/scan",
                        snap.selfCPUPercent,
                        ByteFormatter.formatBytes(snap.selfMemoryBytes, mode: .auto),
                        snap.sampleDurationMs
                    )
                    if self.statusState.selfOverheadText != text {
                        self.statusState.selfOverheadText = text
                    }
                }
                self.processes = procs
                self.groupedApps = grouped
                self.healthScoreReport = scoreReport
                self.baselineComparison = baseline
                self.rootCauses = rootCauses
                self.advisorFindings = findings
                self.timelineLive2m = snapLive2m
                self.timelineMin15 = snapMin15
                self.timelineHour1 = snapHour1
                self.timelineHour24 = snapHour24
                self.recordingElapsedSeconds = snapElapsed
                self.appProfiles = snapProfiles
                self.worstMoments = snapWorstMoments
                if let bytes = updatedSavedBytes {
                    self.savedTrendBytes = bytes
                }
                if let vols = refreshedVolumes {
                    self.mountedVolumes = vols
                    self.externalDrives = vols.filter { !$0.isInternal || $0.isRemovable }
                }

                if let sample = maybeSample {
                    self.history.append(sample)
                    if self.history.count > self.maxHistoryCount {
                        self.history.removeFirst(self.history.count - self.maxHistoryCount)
                    }
                }

                // Update active Before-and-After Verification watcher if running
                if let session = self.activeVerification {
                    self.verificationEvaluation = IntelligenceEngine.evaluateVerification(
                        session: session,
                        currentCPU: snap.totalCPUPercent,
                        currentMemoryPercent: snap.memoryUsedPercent,
                        currentPressureRank: pressureRank,
                        now: now
                    )
                }

                if !isCalibratingTick, let settings = self.settings, let alertManager = self.alertManager {
                    alertManager.evaluate(snapshot: snap, topApp: grouped.first, settings: settings)
                }
                self.isSampling = false
            }
            }
        }
    }

    // MARK: - Darwin / Mach Readers

    private func readCPUUsage(host: host_t) -> (user: Double, system: Double, idle: Double) {
        var info = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let kr = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(host, HOST_CPU_LOAD_INFO, rebound, &count)
            }
        }
        guard kr == KERN_SUCCESS else {
            return (0, 0, 100)
        }

        let user = UInt64(info.cpu_ticks.0)
        let system = UInt64(info.cpu_ticks.1)
        let idle = UInt64(info.cpu_ticks.2)
        let nice = UInt64(info.cpu_ticks.3)

        defer { prevCPUTicks = (user, system, idle, nice) }

        guard let prev = prevCPUTicks else {
            return (0, 0, 100)
        }

        let dUser = user >= prev.user ? user - prev.user : 0
        let dSys = system >= prev.system ? system - prev.system : 0
        let dIdle = idle >= prev.idle ? idle - prev.idle : 0
        let dNice = nice >= prev.nice ? nice - prev.nice : 0
        let total = dUser + dSys + dIdle + dNice
        guard total > 0 else {
            return (0, 0, 100)
        }

        let userPct = (Double(dUser + dNice) / Double(total)) * 100.0
        let sysPct = (Double(dSys) / Double(total)) * 100.0
        let idlePct = max(0, 100.0 - userPct - sysPct)
        return (userPct, sysPct, idlePct)
    }

    private func readMemoryStats(
        host: host_t,
        totalBytes: UInt64
    ) -> (active: UInt64, wired: UInt64, compressed: UInt64, free: UInt64, used: UInt64, pressure: HealthLevel) {
        var pageSize: vm_size_t = 4096
        host_page_size(host, &pageSize)
        let ps = UInt64(pageSize)

        var vm = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let kr = withUnsafeMutablePointer(to: &vm) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(host, HOST_VM_INFO64, rebound, &count)
            }
        }
        guard kr == KERN_SUCCESS else {
            return (0, 0, 0, totalBytes, 0, .calm)
        }

        let active = UInt64(vm.active_count) * ps
        let wired = UInt64(vm.wire_count) * ps
        let compressed = UInt64(vm.compressor_page_count) * ps
        let free = (UInt64(vm.free_count) + UInt64(vm.speculative_count)) * ps

        // Match Activity Monitor's "Memory Used" formula closely
        let internalPages = UInt64(vm.internal_page_count)
        let purgeablePages = UInt64(vm.purgeable_count)
        let appPages = internalPages >= purgeablePages ? (internalPages - purgeablePages) : UInt64(vm.active_count)
        let used = min(totalBytes, (appPages * ps) + wired + compressed)

        let pressure: HealthLevel
        if let kernelLevel = Self.readKernelMemoryPressureLevel() {
            switch kernelLevel {
            case 4: pressure = .heavy
            case 2: pressure = .busy
            default: pressure = .calm
            }
        } else {
            let rank = TelemetryMath.fallbackMemoryPressureRank(usedBytes: used, totalBytes: totalBytes)
            switch rank {
            case 2: pressure = .heavy
            case 1: pressure = .busy
            default: pressure = .calm
            }
        }

        return (active, wired, compressed, free, used, pressure)
    }

    private func readNetworkThroughput(
        nowMono: TimeInterval
    ) -> (inRate: Double, outRate: Double, interfaces: [String], interfaceStats: [NetworkInterfaceStats], skippedResets: Int) {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else {
            return (0, 0, [], [], 0)
        }
        defer { freeifaddrs(first) }

        var physicalMap: [String: NetworkCounters] = [:]
        var fallbackMap: [String: NetworkCounters] = [:]
        var vpnMap: [String: NetworkCounters] = [:]

        // Track counters per interface name to survive Wi-Fi <-> Ethernet / VPN switching cleanly
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let ptr = cursor {
            let ifa = ptr.pointee
            let flags = Int32(bitPattern: ifa.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            if isUp && !isLoopback,
               let addr = ifa.ifa_addr,
               addr.pointee.sa_family == UInt8(AF_LINK),
               let namePtr = ifa.ifa_name,
               let dataRaw = ifa.ifa_data {
                let name = String(cString: namePtr)
                let data = dataRaw.assumingMemoryBound(to: if_data.self).pointee
                let counters = NetworkCounters(inBytes: UInt64(data.ifi_ibytes), outBytes: UInt64(data.ifi_obytes))

                if name.hasPrefix("utun") || name.hasPrefix("ipsec") || name.hasPrefix("ppp") {
                    if counters.inBytes > 0 || counters.outBytes > 0 {
                        vpnMap[name] = counters
                    }
                } else if name.hasPrefix("en") || name.hasPrefix("pdp_ip") {
                    if counters.inBytes > 0 || counters.outBytes > 0 || name == "en0" {
                        physicalMap[name] = counters
                    }
                } else if !name.hasPrefix("awdl") && !name.hasPrefix("llw") &&
                            !name.hasPrefix("bridge") && !name.hasPrefix("gif") &&
                            !name.hasPrefix("stf") && !name.hasPrefix("anpi") {
                    if counters.inBytes > 0 || counters.outBytes > 0 {
                        fallbackMap[name] = counters
                    }
                }
            }
            cursor = ifa.ifa_next
        }

        var currentMap = physicalMap.isEmpty ? fallbackMap : physicalMap
        for (k, v) in vpnMap {
            currentMap[k] = v
        }

        let dt = prevNetTimestamp.map { nowMono - $0 } ?? 0
        let computed = TelemetryMath.computeNetworkInterfaceDeltas(
            previous: prevNetByInterface,
            current: currentMap,
            dt: dt
        )

        prevNetByInterface = currentMap
        prevNetTimestamp = nowMono

        let physicalNames = computed.interfaces.filter { !$0.isVirtualVPN }.map { $0.name }.sorted()
        return (
            computed.total.inBytesPerSec,
            computed.total.outBytesPerSec,
            physicalNames,
            computed.interfaces,
            computed.total.skippedResetCount
        )
    }

    private func readProcesses(
        nowMono: TimeInterval,
        runningMap: [Int32: RunningAppMeta]
    ) -> (entries: [ProcessEntry], totalDiskReadRate: Double, totalDiskWriteRate: Double, unreadableCount: Int, pidReuseResets: Int, selfCPU: Double, selfMemory: UInt64) {
        let estimatedCount = proc_listallpids(nil, 0)
        let capacity = max(256, Int(estimatedCount) + 128)
        var pids = [pid_t](repeating: 0, count: capacity)
        let bufSize = Int32(pids.count * MemoryLayout<pid_t>.stride)
        let actualCount = pids.withUnsafeMutableBytes { rawBuf in
            proc_listallpids(rawBuf.baseAddress, bufSize)
        }
        guard actualCount > 0 else {
            return ([], 0, 0, 0, 0, 0, 0)
        }
        let pidCount = min(Int(actualCount), pids.count)

        let pathBufferSize = 4096
        var pathBuffer: [CChar]? = nil
        var newPrevSamples: [Int32: ProcessDeltaState] = [:]
        newPrevSamples.reserveCapacity(pidCount)
        var newMetaCache: [Int32: CachedProcessMeta] = [:]
        newMetaCache.reserveCapacity(pidCount)

        var entries: [ProcessEntry] = []
        entries.reserveCapacity(pidCount)

        var totalReadRate: Double = 0
        var totalWriteRate: Double = 0
        var unreadableCount = 0
        var pidReuseResets = 0
        var selfCPU: Double = 0
        var selfMemory: UInt64 = 0
        let wallNow = Date().timeIntervalSince1970

        for i in 0..<pidCount {
            let pid = pids[i]
            if pid <= 0 { continue }

            var bsdInfo = proc_bsdinfo()
            let bsdSize = Int32(MemoryLayout<proc_bsdinfo>.stride)
            let bsdRead = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsdInfo, bsdSize)
            if bsdRead != bsdSize {
                unreadableCount += 1
                continue
            }

            let ppid = Int32(bsdInfo.pbi_ppid)
            let uid = bsdInfo.pbi_uid
            let rawNameLong = Self.cTupleToString(bsdInfo.pbi_name)
            let rawNameShort = Self.cTupleToString(bsdInfo.pbi_comm)
            let rawName = rawNameLong.isEmpty ? rawNameShort : rawNameLong

            let identity = ProcessIdentity(
                pid: pid,
                startTimeSec: bsdInfo.pbi_start_tvsec,
                startTimeUSec: bsdInfo.pbi_start_tvusec
            )

            // Task info (CPU fallback + thread count + RSS fallback)
            var taskInfo = proc_taskinfo()
            let taskSize = Int32(MemoryLayout<proc_taskinfo>.stride)
            let hasTaskInfo = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, taskSize) == taskSize

            // Resource usage V2 (physical memory footprint + disk I/O + wakeups)
            var usage = rusage_info_v2()
            let rusageOK = withUnsafeMutablePointer(to: &usage) { ptr -> Int32 in
                ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rebound in
                    proc_pid_rusage(pid, RUSAGE_INFO_V2, rebound)
                }
            } == 0

            if !rusageOK && !hasTaskInfo {
                unreadableCount += 1
            }

            let cpuTicks: UInt64
            let memoryBytes: UInt64
            let diskReadBytes: UInt64
            let diskWriteBytes: UInt64
            let wakeups: UInt64
            let threads: Int

            if rusageOK {
                cpuTicks = usage.ri_user_time &+ usage.ri_system_time
                memoryBytes = usage.ri_phys_footprint > 0
                    ? usage.ri_phys_footprint
                    : (hasTaskInfo ? taskInfo.pti_resident_size : 0)
                diskReadBytes = usage.ri_diskio_bytesread
                diskWriteBytes = usage.ri_diskio_byteswritten
                wakeups = usage.ri_pkg_idle_wkups &+ usage.ri_interrupt_wkups
            } else {
                cpuTicks = hasTaskInfo ? (taskInfo.pti_total_user &+ taskInfo.pti_total_system) : 0
                memoryBytes = hasTaskInfo ? taskInfo.pti_resident_size : 0
                diskReadBytes = 0
                diskWriteBytes = 0
                wakeups = 0
            }
            threads = hasTaskInfo ? Int(taskInfo.pti_threadnum) : 0

            let cpuTotalNs = Double(cpuTicks) * Double(timebaseNumer) / Double(timebaseDenom)

            let delta = TelemetryMath.computeProcessDelta(
                previous: prevProcSamples[pid],
                currentIdentity: identity,
                currentCPUTotalNs: cpuTotalNs,
                currentDiskReadBytes: diskReadBytes,
                currentDiskWriteBytes: diskWriteBytes,
                currentWakeups: wakeups,
                nowMonotonic: nowMono
            )
            if delta.wasResetForPIDReuse {
                pidReuseResets += 1
            }

            newPrevSamples[pid] = ProcessDeltaState(
                identity: identity,
                cpuTotalNs: cpuTotalNs,
                diskReadBytes: diskReadBytes,
                diskWriteBytes: diskWriteBytes,
                wakeups: wakeups,
                monotonicTimestamp: nowMono
            )

            let cpuPercent = delta.cpuPercent
            let readRate = delta.diskReadBytesPerSec
            let writeRate = delta.diskWriteBytesPerSec
            let wakeupsPerSec = delta.wakeupsPerSec

            if pid == ownPID {
                selfCPU = cpuPercent
                selfMemory = memoryBytes
            }

            totalReadRate += readRate
            totalWriteRate += writeRate

            // Relative energy score inspired by CPU + wakeups
            let energyScore = max(0, cpuPercent + (wakeupsPerSec * 0.08))

            let runMeta = runningMap[pid]
            let isRegularGUI = runMeta?.isRegularApp ?? false
            let meta: CachedProcessMeta
            if let cached = staticMetaCache[pid],
               cached.identity == identity,
               cached.rawName == rawName,
               cached.isRegularGUI == isRegularGUI,
               cached.bundleId == runMeta?.bundleId,
               (cached.bundleURL != nil || runMeta?.bundleURL == nil) {
                meta = cached
            } else {
                var execPath = ""
                if pathBuffer == nil {
                    pathBuffer = [CChar](repeating: 0, count: pathBufferSize)
                }
                if var buf = pathBuffer {
                    let pathLen = proc_pidpath(pid, &buf, UInt32(pathBufferSize))
                    if pathLen > 0 {
                        execPath = String(cString: buf)
                    }
                    pathBuffer = buf
                }
                let bundleURL = ProcessCatalog.extractAppBundleURL(from: execPath) ?? runMeta?.bundleURL
                let isProtected = ProcessCatalog.isProtectedSystem(name: rawName, path: execPath, pid: pid)
                let category = ProcessCatalog.classifyCategory(
                    name: rawName,
                    path: execPath,
                    uid: uid,
                    isRegularGUIApp: isRegularGUI,
                    isProtected: isProtected
                )
                let displayName = ProcessCatalog.friendlyDisplayName(
                    rawName: rawName,
                    bundleURL: bundleURL,
                    runningAppName: runMeta?.localizedName
                )
                let groupKey: String
                if let bundleURL = bundleURL {
                    groupKey = "bundle:\(bundleURL.path)"
                } else {
                    groupKey = "pid:\(pid)"
                }
                let explanation = ProcessCatalog.explanation(
                    for: rawName,
                    displayName: displayName,
                    category: category,
                    isProtected: isProtected
                )
                meta = CachedProcessMeta(
                    identity: identity,
                    rawName: rawName,
                    execPath: execPath,
                    bundleURL: bundleURL,
                    bundleId: runMeta?.bundleId,
                    isProtected: isProtected,
                    isRegularGUI: isRegularGUI,
                    category: category,
                    displayName: displayName,
                    groupKey: groupKey,
                    explanation: explanation
                )
            }
            newMetaCache[pid] = meta

            let startSec = TimeInterval(bsdInfo.pbi_start_tvsec)
            let elapsed = startSec > 0 ? max(0, wallNow - startSec) : 0

            entries.append(
                ProcessEntry(
                    pid: pid,
                    ppid: ppid,
                    uid: uid,
                    name: meta.rawName,
                    displayName: meta.displayName,
                    groupKey: meta.groupKey,
                    bundleId: meta.bundleId,
                    executablePath: meta.execPath,
                    bundleURL: meta.bundleURL,
                    category: meta.category,
                    cpuPercent: cpuPercent,
                    memoryBytes: memoryBytes,
                    diskReadBytesPerSec: readRate,
                    diskWriteBytesPerSec: writeRate,
                    threads: threads,
                    wakeupsPerSec: wakeupsPerSec,
                    energyScore: energyScore,
                    isProtectedSystem: meta.isProtected,
                    isCurrentUser: uid == currentUID,
                    isOwnedByRoot: uid == 0,
                    isRegularGUIApp: meta.isRegularGUI,
                    plainExplanation: meta.explanation,
                    elapsedSeconds: elapsed,
                    startTimeSec: bsdInfo.pbi_start_tvsec,
                    startTimeUSec: bsdInfo.pbi_start_tvusec
                )
            )
        }

        prevProcSamples = newPrevSamples
        staticMetaCache = newMetaCache
        return (entries, totalReadRate, totalWriteRate, unreadableCount, pidReuseResets, selfCPU, selfMemory)
    }

    // MARK: - Grouping, Health & Advisor

    static func buildGroupedApps(from entries: [ProcessEntry]) -> [GroupedAppEntry] {
        let groupedDict = Dictionary(grouping: entries, by: { $0.groupKey })
        var results: [GroupedAppEntry] = []
        results.reserveCapacity(groupedDict.count)

        for (key, group) in groupedDict {
            guard !group.isEmpty else { continue }
            // Prefer regular GUI app or shallowest parent PID as primary
            let sortedForPrimary = group.sorted { a, b in
                if a.isRegularGUIApp != b.isRegularGUIApp { return a.isRegularGUIApp }
                if a.executablePath.contains("Helper") != b.executablePath.contains("Helper") {
                    return !a.executablePath.contains("Helper")
                }
                return a.memoryBytes > b.memoryBytes
            }
            let primary = sortedForPrimary[0]
            let sortedByMem = group.sorted { $0.memoryBytes > $1.memoryBytes }

            let totalCPU = group.reduce(0.0) { $0 + $1.cpuPercent }
            let totalMem = group.reduce(UInt64(0)) { $0 &+ $1.memoryBytes }
            let totalDisk = group.reduce(0.0) { $0 + $1.totalDiskBytesPerSec }
            let totalEnergy = group.reduce(0.0) { $0 + $1.energyScore }
            let totalThreads = group.reduce(0) { $0 + $1.threads }
            let anyProtected = group.contains { $0.isProtectedSystem }
            let allCurrentUser = group.allSatisfy { $0.isCurrentUser }
            let anyRoot = group.contains { $0.isOwnedByRoot }
            let anyGUI = group.contains { $0.isRegularGUIApp }
            let category: ProcessCategory = anyGUI
                ? (primary.category == .system ? .system : .apps)
                : primary.category

            let explanation: String
            if group.count > 1 && category == .apps {
                explanation = "\(primary.plainExplanation) Combining \(group.count) tasks (main app + \(group.count - 1) helper\(group.count - 1 == 1 ? "" : "s"))."
            } else {
                explanation = primary.plainExplanation
            }

            results.append(
                GroupedAppEntry(
                    id: key,
                    displayName: primary.displayName,
                    primaryPID: primary.pid,
                    bundleId: primary.bundleId,
                    bundleURL: primary.bundleURL,
                    executablePath: primary.executablePath,
                    category: category,
                    processes: sortedByMem,
                    totalCPUPercent: totalCPU,
                    totalMemoryBytes: totalMem,
                    totalDiskBytesPerSec: totalDisk,
                    totalEnergyScore: totalEnergy,
                    totalThreads: totalThreads,
                    isProtectedSystem: anyProtected,
                    isCurrentUser: allCurrentUser,
                    isOwnedByRoot: anyRoot,
                    isRegularGUIApp: anyGUI,
                    plainExplanation: explanation,
                    isGrouped: group.count > 1,
                    primaryStartSec: primary.startTimeSec,
                    primaryStartUSec: primary.startTimeUSec,
                    primaryRawName: primary.name
                )
            )
        }

        return results.sorted { $0.totalMemoryBytes > $1.totalMemoryBytes }
    }

    static func buildRootCauses(
        snapshot: SystemSnapshot,
        grouped: [GroupedAppEntry],
        profiles: [String: AppBehaviorProfile],
        externalDrives: [ExternalDriveInfo] = []
    ) -> [RootCauseAssessment] {
        var list: [RootCauseAssessment] = []

        if snapshot.isCalibrating {
            return [
                RootCauseAssessment(
                    title: "Calibrating your first baseline",
                    severityRank: 0,
                    confidence: "Low",
                    durationLabel: "Just started",
                    evidence: "Collecting delta counters on tick 1.",
                    explanation: "ClearTask waits for one full interval before blaming any app.",
                    suggestion: "Wait 2 seconds for live findings to appear.",
                    relatedAppName: nil,
                    relatedPID: nil,
                    isProtected: true,
                    helpKey: "explain.root_cause"
                )
            ]
        }

        // 1. Sustained or correlated CPU culprit
        if let topCPU = grouped.max(by: { $0.totalCPUPercent < $1.totalCPUPercent }), topCPU.totalCPUPercent >= 35 {
            let prof = profiles[topCPU.id]
            let sustained = prof?.sustainedHighCPUSamples ?? 0
            let isKernel = topCPU.displayName.lowercased().contains("kernel_task")
            let corr = IntelligenceEngine.correlateSignals(
                appName: topCPU.displayName,
                cpuPercent: topCPU.totalCPUPercent,
                diskBytesPerSec: topCPU.totalDiskBytesPerSec,
                memoryPressureRank: Self.rank(for: snapshot.memoryPressure),
                thermalRank: Self.rank(for: snapshot.thermalLevel),
                sustainedHighCPUSamples: sustained,
                profileSampleCount: prof?.sampleCount ?? 1,
                unreadableProcessCount: snapshot.unreadableProcessCount
            )
            let severity = (snapshot.totalCPUPercent >= 80 || topCPU.totalCPUPercent >= 150 || (corr.isSustained && corr.signals.count >= 2)) ? 2 : 1
            let duration = sustained >= 30 ? "Sustained (1m+)" : (sustained >= 6 ? "Ongoing (15s+)" : "Brief spike")
            let avgText = prof.map { String(format: "%.0f%% avg", $0.averageCPUPercent) } ?? "first seen"
            let helperNote = topCPU.helperCount > 0 ? " (including \(topCPU.helperCount) helpers)" : ""

            let suggestion = isKernel
                ? "Leave kernel_task alone — check Mac vents, unplug hot hubs, or close heavy apps."
                : (topCPU.isProtectedSystem
                    ? "Core macOS service (e.g., Spotlight/backup). Usually finishes on its own."
                    : (corr.isSustained
                        ? "If you aren't actively using \(topCPU.displayName), try Quit Gently and watch Before-and-After Verification."
                        : "Looks brief so far — wait ~30s before closing anything."))

            list.append(
                RootCauseAssessment(
                    title: "Processor Power: \(topCPU.displayName)\(helperNote)",
                    severityRank: severity,
                    confidence: corr.confidence,
                    durationLabel: duration,
                    evidence: String(format: "Now %.0f%% CPU • %@ • Disk %@ • %d sample(s)", topCPU.totalCPUPercent, avgText, ByteFormatter.formatRate(topCPU.totalDiskBytesPerSec), prof?.sampleCount ?? 1),
                    explanation: topCPU.plainExplanation,
                    suggestion: suggestion,
                    relatedAppName: topCPU.displayName,
                    relatedPID: topCPU.primaryPID,
                    isProtected: topCPU.isProtectedSystem,
                    helpKey: "explain.correlation",
                    matchedSignals: corr.signals,
                    observedAt: snapshot.timestamp
                )
            )
        }

        // 2. Memory Pressure + Swap
        if snapshot.memoryPressure != .calm || snapshot.swapUsedBytes > 2_000_000_000 {
            let topMem = grouped.first(where: { $0.category == .apps && !$0.isProtectedSystem }) ?? grouped.first
            let swapText = ByteFormatter.formatBytes(snapshot.swapUsedBytes, mode: .auto)
            let severity = snapshot.memoryPressure == .heavy ? 2 : 1
            list.append(
                RootCauseAssessment(
                    title: "Memory Pressure is \(snapshot.memoryPressure == .heavy ? "Red (High)" : (snapshot.memoryPressure == .busy ? "Yellow (Tight)" : "Normal with Swap"))",
                    severityRank: severity,
                    confidence: snapshot.memoryPressure == .calm ? "Medium" : "High",
                    durationLabel: "Live kernel signal",
                    evidence: String(format: "Memory %.0f%% used • Swap: %@", snapshot.memoryUsedPercent, swapText),
                    explanation: "When fast memory fills up, macOS borrows SSD Swap space, which can cause beachballs.",
                    suggestion: topMem != nil
                        ? "Close unused tabs or gently quit \(topMem!.displayName), then watch the 90-second Verification check."
                        : "Close unused apps to reduce Swap usage.",
                    relatedAppName: topMem?.displayName,
                    relatedPID: topMem?.primaryPID,
                    isProtected: topMem?.isProtectedSystem ?? true,
                    helpKey: "metric.memory"
                )
            )
        }

        // 3. Thermal state
        if snapshot.thermalState != .nominal {
            list.append(
                RootCauseAssessment(
                    title: "Thermal State: \(snapshot.thermalLabel)",
                    severityRank: snapshot.thermalLevel == .heavy ? 2 : 1,
                    confidence: "High",
                    durationLabel: "Live macOS API",
                    evidence: "Apple ProcessInfo.thermalState = \(snapshot.thermalLabel)",
                    explanation: "Warm Macs temporarily reduce speed to protect battery and chip health.",
                    suggestion: "Set your Mac on a hard desk, keep vents clear, and pause heavy exports.",
                    relatedAppName: nil,
                    relatedPID: nil,
                    isProtected: true,
                    helpKey: "metric.thermal"
                )
            )
        }

        // 4. Unusual apps compared to their OWN rolling history
        for g in grouped where !(g.isProtectedSystem) {
            if let prof = profiles[g.id], prof.isUnusualNow, let reason = prof.unusualReason {
                // Avoid duplicating top CPU card with identical app if already listed above
                if list.contains(where: { $0.relatedAppName == g.displayName }) { continue }
                list.append(
                    RootCauseAssessment(
                        title: "Unusual Change: \(g.displayName)",
                        severityRank: 1,
                        confidence: prof.sampleCount >= 12 ? "High" : "Medium",
                        durationLabel: "vs. own history",
                        evidence: "\(reason) (\(prof.sampleCount) samples)",
                        explanation: g.plainExplanation,
                        suggestion: "Inspect \(g.displayName)'s App Profile in Apps & Tasks before deciding to close it.",
                        relatedAppName: g.displayName,
                        relatedPID: g.primaryPID,
                        isProtected: g.isProtectedSystem,
                        helpKey: "apps.profile"
                    )
                )
                if list.count >= 6 { break }
            }
        }

        // 5. Low storage
        if snapshot.diskFreeBytes < 20_000_000_000 {
            let freeText = ByteFormatter.formatDiskGB(snapshot.diskFreeBytes)
            list.append(
                RootCauseAssessment(
                    title: "Low Free Storage (\(freeText) left)",
                    severityRank: snapshot.diskFreeBytes < 10_000_000_000 ? 2 : 1,
                    confidence: "High",
                    durationLabel: "APFS capacity",
                    evidence: "Only \(freeText) available on main drive.",
                    explanation: "macOS needs free disk space for Swap overflow and updates.",
                    suggestion: "Keep 15–20 GB free by clearing old installers, downloads, or large unused videos.",
                    relatedAppName: nil,
                    relatedPID: nil,
                    isProtected: true,
                    helpKey: "metric.storage"
                )
            )
        }

        // 6. High Live Power Draw on battery (>= 25 W)
        if snapshot.hasBattery && !snapshot.isOnACPower, let watts = snapshot.livePower.primaryWatts, watts >= 25.0 {
            let topEnergy = grouped.first(where: { !$0.isProtectedSystem })
            list.append(
                RootCauseAssessment(
                    title: String(format: "High Battery Power Draw (%.1f W)", watts),
                    severityRank: watts >= 40.0 ? 2 : 1,
                    confidence: "High",
                    durationLabel: "AppleSmartBattery",
                    evidence: String(format: "Measured %.1f W on battery (%d%% left)", watts, snapshot.batteryPercent),
                    explanation: "Heavy power draw drains your MacBook battery faster and generates heat.",
                    suggestion: topEnergy != nil ? "Quit \(topEnergy!.displayName) if unused, lower screen brightness, or plug in your charger." : "Lower screen brightness or pause heavy background jobs.",
                    relatedAppName: topEnergy?.displayName,
                    relatedPID: topEnergy?.primaryPID,
                    isProtected: topEnergy?.isProtectedSystem ?? true,
                    helpKey: "diag.live_power"
                )
            )
        }

        // 7. Nearly full external drive(s)
        for drive in externalDrives where drive.isLow {
            let freeText = ByteFormatter.formatDiskGB(drive.freeBytes)
            list.append(
                RootCauseAssessment(
                    title: "External Drive Low Space: \(drive.name) (\(freeText) left)",
                    severityRank: drive.isVeryLow ? 2 : 1,
                    confidence: "High",
                    durationLabel: "Mounted volume",
                    evidence: "\(freeText) free of \(ByteFormatter.formatDiskGB(drive.totalBytes)) (\(String(format: "%.0f%%", drive.freePercent)) free)",
                    explanation: "Full external drives can slow down or fail backups and file copies.",
                    suggestion: "Open Diagnostics → Storage → Show in Finder to review old files yourself.",
                    relatedAppName: nil,
                    relatedPID: nil,
                    isProtected: true,
                    helpKey: "diag.external_drives"
                )
            )
            if list.count >= 8 { break }
        }

        if list.isEmpty {
            list.append(
                RootCauseAssessment(
                    title: "No performance bottleneck detected",
                    severityRank: 0,
                    confidence: "High",
                    durationLabel: "Right now",
                    evidence: String(format: "CPU %.0f%% • Memory Pressure Green • Thermal Cool", snapshot.totalCPUPercent),
                    explanation: "Everything looks calm and well within normal macOS limits.",
                    suggestion: "Nothing needs to be closed.",
                    relatedAppName: nil,
                    relatedPID: nil,
                    isProtected: true,
                    helpKey: "explain.score"
                )
            )
        }

        return list.sorted { $0.severityRank > $1.severityRank }
    }

    static func buildAdvisorFindings(
        snapshot: SystemSnapshot,
        grouped: [GroupedAppEntry],
        externalDrives: [ExternalDriveInfo] = []
    ) -> [AdvisorFinding] {
        var list: [AdvisorFinding] = []

        // 1. CPU Check
        if let topCPU = grouped.max(by: { $0.totalCPUPercent < $1.totalCPUPercent }), topCPU.totalCPUPercent >= 35 {
            let level: HealthLevel = snapshot.totalCPUPercent >= 80 || topCPU.totalCPUPercent >= 150 ? .heavy : .busy
            let pctText = String(format: "%.0f%%", topCPU.totalCPUPercent)
            let isKernel = topCPU.displayName.lowercased().contains("kernel_task")
            let suggestion = isKernel
                ? "Do NOT quit kernel_task. Check airflow/vents, unplug warm hubs, or pause heavy video/rendering apps."
                : (topCPU.isProtectedSystem
                    ? "This is a core macOS service (like Spotlight or backup). Usually settles down within a few minutes."
                    : "If you are not actively using \(topCPU.displayName), try Quit Gently in Apps & Tasks.")
            list.append(
                AdvisorFinding(
                    title: "Top Processor User: \(topCPU.displayName) (\(pctText))",
                    level: level,
                    explanation: topCPU.plainExplanation,
                    suggestion: suggestion,
                    relatedAppName: topCPU.displayName,
                    helpKey: "metric.cpu"
                )
            )
        }

        // 2. Memory Pressure & Swap
        if snapshot.memoryPressure != .calm || snapshot.swapUsedBytes > 2_000_000_000 {
            let topMem = grouped.first(where: { $0.category == .apps }) ?? grouped.first
            let swapText = ByteFormatter.formatBytes(snapshot.swapUsedBytes, mode: .auto)
            list.append(
                AdvisorFinding(
                    title: "Memory Pressure is \(snapshot.memoryPressure == .heavy ? "Red (High)" : (snapshot.memoryPressure == .busy ? "Yellow (Tight)" : "Normal with Swap"))",
                    level: snapshot.memoryPressure == .calm ? .busy : snapshot.memoryPressure,
                    explanation: "macOS is currently using \(swapText) of Swap (overflow space on your SSD).",
                    suggestion: topMem != nil
                        ? "Close unused tabs or gently quit \(topMem!.displayName) to lower pressure."
                        : "Close unused apps to reduce Swap usage.",
                    relatedAppName: topMem?.displayName,
                    helpKey: "metric.memory"
                )
            )
        }

        // 3. Battery Power Drain
        if snapshot.hasBattery && !snapshot.isOnACPower {
            if let topEnergy = grouped.first(where: { !$0.isProtectedSystem && $0.totalEnergyScore >= 25 }) {
                list.append(
                    AdvisorFinding(
                        title: "Battery Tip: \(topEnergy.displayName) is draining power",
                        level: topEnergy.totalEnergyScore >= 70 ? .heavy : .busy,
                        explanation: "While unplugged, background activity and wake-ups shorten battery runtime.",
                        suggestion: "If you do not need \(topEnergy.displayName) right now, quitting it can extend battery life.",
                        relatedAppName: topEnergy.displayName,
                        helpKey: "metric.energy"
                    )
                )
            }
        }

        // 3b. High Live Power Draw on battery (>= 25 W)
        if snapshot.hasBattery && !snapshot.isOnACPower, let watts = snapshot.livePower.primaryWatts, watts >= 25.0 {
            let topEnergy = grouped.first(where: { !$0.isProtectedSystem })
            list.append(
                AdvisorFinding(
                    title: String(format: "High Battery Power Draw (%.1f W)", watts),
                    level: watts >= 40.0 ? .heavy : .busy,
                    explanation: String(format: "Measured %.1f W on battery (%d%% left). Heavy power draw drains battery faster and creates heat.", watts, snapshot.batteryPercent),
                    suggestion: topEnergy != nil ? "Quit \(topEnergy!.displayName) if unused, lower screen brightness, or plug in your charger." : "Lower screen brightness or pause heavy background jobs.",
                    relatedAppName: topEnergy?.displayName,
                    helpKey: "diag.live_power"
                )
            )
        }

        // 4. Thermal Check
        if snapshot.thermalState != .nominal {
            list.append(
                AdvisorFinding(
                    title: "Temperature State: \(snapshot.thermalLabel)",
                    level: snapshot.thermalLevel,
                    explanation: "When a Mac gets warm, macOS temporarily trims speed to protect hardware.",
                    suggestion: "Place your Mac on a hard flat desk, keep vents clear, and close heavy background exports.",
                    relatedAppName: nil,
                    helpKey: "metric.thermal"
                )
            )
        }

        // 5. Disk Activity
        if let topDisk = grouped.max(by: { $0.totalDiskBytesPerSec < $1.totalDiskBytesPerSec }),
           topDisk.totalDiskBytesPerSec > 40_000_000 {
            let speed = ByteFormatter.formatRate(topDisk.totalDiskBytesPerSec)
            list.append(
                AdvisorFinding(
                    title: "Heavy Disk Activity: \(topDisk.displayName) (\(speed))",
                    level: .busy,
                    explanation: "Heavy reading or writing can temporarily make opening apps feel slightly slower.",
                    suggestion: "Normal during backups, large copies, or app installs — let it finish cleanly before restarting.",
                    relatedAppName: topDisk.displayName,
                    helpKey: "metric.disk"
                )
            )
        }

        // 6. Low Storage
        if snapshot.diskFreeBytes < 20_000_000_000 {
            let freeText = ByteFormatter.formatDiskGB(snapshot.diskFreeBytes)
            list.append(
                AdvisorFinding(
                    title: "Low Free Storage (\(freeText) left)",
                    level: snapshot.diskFreeBytes < 10_000_000_000 ? .heavy : .busy,
                    explanation: "macOS needs free drive space for temporary Swap memory and updates.",
                    suggestion: "Aim for at least 15–20 GB free by clearing old installers, downloads, or unneeded videos.",
                    relatedAppName: nil,
                    helpKey: "metric.storage"
                )
            )
        }

        // 6b. Low External Drives
        for drive in externalDrives where drive.isLow {
            let freeText = ByteFormatter.formatDiskGB(drive.freeBytes)
            list.append(
                AdvisorFinding(
                    title: "Low space on \(drive.name) (\(freeText) left)",
                    level: drive.isVeryLow ? .heavy : .busy,
                    explanation: "Mounted external drive is getting full (\(String(format: "%.0f%%", drive.freePercent)) free), which can slow backups.",
                    suggestion: "Review files safely via Diagnostics → Storage → Show in Finder.",
                    relatedAppName: nil,
                    helpKey: "diag.external_drives"
                )
            )
        }

        // 7. Long Uptime
        if snapshot.uptimeSeconds > 14 * 24 * 3600 {
            let days = Int(snapshot.uptimeSeconds / 86400)
            list.append(
                AdvisorFinding(
                    title: "Your Mac hasn't restarted in \(days) days",
                    level: .busy,
                    explanation: "Long uptime lets small background memory leftovers build up over time.",
                    suggestion: "Save your open work and restart via Apple menu → Restart when convenient.",
                    relatedAppName: nil,
                    helpKey: "metric.uptime"
                )
            )
        }

        if list.isEmpty {
            list.append(
                AdvisorFinding(
                    title: "Nothing looks wrong right now",
                    level: .calm,
                    explanation: "CPU, Memory Pressure, Disk Space, Temperature, and Power all look healthy.",
                    suggestion: "You are all set — no apps need to be closed.",
                    relatedAppName: nil,
                    helpKey: "metric.health"
                )
            )
        }

        return list.sorted { $0.level > $1.level }
    }

    // MARK: - Safe Actions (with live TOCTOU PID-reuse revalidation & local audit log)

    private func readLiveIdentity(pid: Int32) -> (sec: UInt64, usec: UInt64, rawName: String)? {
        var bsdInfo = proc_bsdinfo()
        let bsdSize = Int32(MemoryLayout<proc_bsdinfo>.stride)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsdInfo, bsdSize) == bsdSize else {
            return nil
        }
        let longName = Self.cTupleToString(bsdInfo.pbi_name)
        let shortName = Self.cTupleToString(bsdInfo.pbi_comm)
        return (bsdInfo.pbi_start_tvsec, bsdInfo.pbi_start_tvusec, longName.isEmpty ? shortName : longName)
    }

    private func recordAudit(action: String, target: TerminationTarget, result: String, detail: String) {
        let entry = ActionAuditEntry(
            timestamp: Date(),
            actionLabel: action,
            targetName: target.displayName,
            pid: target.pid,
            resultLabel: result,
            detail: detail
        )
        actionAuditLog = ProcessSafety.appendAudit(existing: actionAuditLog, entry: entry)
    }

    func executeTermination(target: TerminationTarget) -> ProcessActionResult {
        let actionLabel = target.isForce ? "Force Quit" : "Quit Gently"
        let live = readLiveIdentity(pid: target.pid)
        let check = ProcessSafety.validateBeforeTermination(
            target: target,
            liveStartSec: live?.sec,
            liveStartUSec: live?.usec,
            liveRawName: live?.rawName
        )

        switch check {
        case .blockedProtected(let msg):
            recordAudit(action: actionLabel, target: target, result: "Blocked (Protected)", detail: msg)
            return .needsAdminOrProtected(msg)
        case .blockedProcessGone(let msg):
            recordAudit(action: actionLabel, target: target, result: "Skipped (Already Closed)", detail: msg)
            return .failure(msg)
        case .blockedPIDReused(let msg):
            recordAudit(action: actionLabel, target: target, result: "Blocked (PID Reused)", detail: msg)
            return .needsAdminOrProtected(msg)
        case .blockedNameMismatch(let msg):
            recordAudit(action: actionLabel, target: target, result: "Blocked (Name Changed)", detail: msg)
            return .needsAdminOrProtected(msg)
        case .safeToProceed:
            break
        }

        if target.isForce {
            if let app = NSRunningApplication(processIdentifier: target.pid), app.forceTerminate() {
                startVerification(appName: target.displayName, actionLabel: actionLabel)
                recordAudit(action: actionLabel, target: target, result: "Sent", detail: "forceTerminate() accepted after PID revalidation.")
                setBanner("Force-quit \(target.displayName) — watching for 90s to verify if performance improved.", isWarning: true)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.refreshNow() }
                return .success("Force-quit \(target.displayName).")
            }
            if kill(target.pid, SIGKILL) == 0 {
                startVerification(appName: target.displayName, actionLabel: actionLabel)
                recordAudit(action: actionLabel, target: target, result: "Sent", detail: "SIGKILL sent after PID revalidation.")
                setBanner("Force-quit \(target.displayName) — watching for 90s to verify if performance improved.", isWarning: true)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.refreshNow() }
                return .success("Force-quit \(target.displayName).")
            } else {
                let err = errno
                if err == EPERM {
                    let msg = "macOS blocked Force Quit for \(target.displayName). Standard apps cannot stop root or SIP-protected processes."
                    recordAudit(action: actionLabel, target: target, result: "Denied (EPERM)", detail: msg)
                    return .needsAdminOrProtected(msg)
                }
                let msg = "Could not force-quit \(target.displayName) (error \(err)). It may have already closed."
                recordAudit(action: actionLabel, target: target, result: "Failed", detail: msg)
                return .failure(msg)
            }
        } else {
            if let app = NSRunningApplication(processIdentifier: target.pid), app.terminate() {
                startVerification(appName: target.displayName, actionLabel: actionLabel)
                recordAudit(action: actionLabel, target: target, result: "Sent", detail: "terminate() accepted after PID revalidation.")
                setBanner("Asked \(target.displayName) to quit gently — watching for 90s to verify improvement.", isWarning: false)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in self?.refreshNow() }
                return .success("Sent gentle Quit request to \(target.displayName).")
            }
            if kill(target.pid, SIGTERM) == 0 {
                startVerification(appName: target.displayName, actionLabel: actionLabel)
                recordAudit(action: actionLabel, target: target, result: "Sent", detail: "SIGTERM sent after PID revalidation.")
                setBanner("Sent a polite stop request (SIGTERM) to \(target.displayName) — watching for 90s.", isWarning: false)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in self?.refreshNow() }
                return .success("Sent polite stop request to \(target.displayName).")
            } else {
                let err = errno
                if err == EPERM {
                    let msg = "macOS blocked quitting \(target.displayName) because it belongs to another user or admin (root)."
                    recordAudit(action: actionLabel, target: target, result: "Denied (EPERM)", detail: msg)
                    return .needsAdminOrProtected(msg)
                }
                let msg = "Could not quit \(target.displayName) (error \(err)). It may have already closed."
                recordAudit(action: actionLabel, target: target, result: "Failed", detail: msg)
                return .failure(msg)
            }
        }
    }

    func clearAuditLog() {
        actionAuditLog.removeAll()
    }

    func openApp(bundleURL: URL?, pid: Int32) {
        if let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular {
            app.activate(options: [.activateIgnoringOtherApps])
            return
        }
        if let url = bundleURL {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
        }
    }

    func revealInFinder(path: String, bundleURL: URL?) {
        let targetURL = bundleURL ?? (path.isEmpty ? nil : URL(fileURLWithPath: path))
        guard let url = targetURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func copyDetails(for group: GroupedAppEntry, unitMode: MemoryUnitMode) {
        let mem = ByteFormatter.formatBytes(group.totalMemoryBytes, mode: unitMode)
        let cpu = String(format: "%.1f%%", group.totalCPUPercent)
        let disk = ByteFormatter.formatRate(group.totalDiskBytesPerSec)
        let text = """
        App: \(group.displayName)
        Category: \(group.category.rawValue)
        Primary PID: \(group.primaryPID)\(group.helperCount > 0 ? " (+\(group.helperCount) helpers)" : "")
        Active Memory: \(mem)
        Processor Power: \(cpu)
        Disk Speed: \(disk)
        Protected System: \(group.isProtectedSystem ? "Yes" : "No")
        Path: \(group.bundleURL?.path ?? group.executablePath)
        What it does: \(group.plainExplanation)
        """
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        setBanner("Copied details for \(group.displayName) to clipboard.", isWarning: false)
    }

    func copyDetails(for proc: ProcessEntry, unitMode: MemoryUnitMode) {
        let mem = ByteFormatter.formatBytes(proc.memoryBytes, mode: unitMode)
        let cpu = String(format: "%.1f%%", proc.cpuPercent)
        let text = """
        Process: \(proc.displayName) (\(proc.name))
        PID: \(proc.pid) | Parent PID: \(proc.ppid) | UID: \(proc.uid)
        Active Memory: \(mem)
        Processor Power: \(cpu)
        Threads: \(proc.threads)
        Path: \(proc.executablePath)
        What it does: \(proc.plainExplanation)
        """
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        setBanner("Copied details for \(proc.displayName) (PID \(proc.pid)).", isWarning: false)
    }

    func openLoginItemsSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    func openNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    func dismissBanner() {
        lastActionBanner = nil
        statusState.lastActionBanner = nil
    }

    private func setBanner(_ message: String, isWarning: Bool) {
        DispatchQueue.main.async { [weak self] in
            self?.lastActionBanner = (message, isWarning)
            self?.statusState.lastActionBanner = (message, isWarning)
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) { [weak self] in
                if self?.lastActionBanner?.message == message {
                    self?.lastActionBanner = nil
                    self?.statusState.lastActionBanner = nil
                }
            }
        }
    }

    // MARK: - Low-level Sysctl / Disk / Battery Helpers

    private static func readSysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf)
    }

    private static func readSysctlUInt64(_ name: String) -> UInt64? {
        var value: UInt64 = 0
        var size = MemoryLayout<UInt64>.stride
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return value
    }

    private static func readKernelMemoryPressureLevel() -> Int32? {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.stride
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else {
            return nil
        }
        return level
    }

    private static func readSwapUsage() -> (used: UInt64, total: UInt64) {
        var swap = xsw_usage()
        var size = MemoryLayout<xsw_usage>.stride
        guard sysctlbyname("vm.swapusage", &swap, &size, nil, 0) == 0 else {
            return (0, 0)
        }
        return (swap.xsu_used, swap.xsu_total)
    }

    private static func readLoadAverage1m() -> Double {
        var load = loadavg()
        var size = MemoryLayout<loadavg>.stride
        guard sysctlbyname("vm.loadavg", &load, &size, nil, 0) == 0, load.fscale > 0 else {
            return 0
        }
        return Double(load.ldavg.0) / Double(load.fscale)
    }

    private static func readSystemUptimeSeconds() -> TimeInterval {
        var boot = timeval()
        var size = MemoryLayout<timeval>.stride
        guard sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0 else {
            return ProcessInfo.processInfo.systemUptime
        }
        let now = Date().timeIntervalSince1970
        let bootTime = TimeInterval(boot.tv_sec) + (TimeInterval(boot.tv_usec) / 1_000_000.0)
        return max(0, now - bootTime)
    }

    private static func readRootDiskSpace() -> (free: UInt64, total: UInt64) {
        let rootURL = URL(fileURLWithPath: "/")
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        if let vals = try? rootURL.resourceValues(forKeys: keys) {
            let total = UInt64(max(0, vals.volumeTotalCapacity ?? 0))
            let free = TelemetryMath.pickVolumeFreeBytes(
                importantUsage: vals.volumeAvailableCapacityForImportantUsage,
                basicAvailable: vals.volumeAvailableCapacity.map { Int64($0) }
            )
            return (free, total)
        }
        return (0, 0)
    }

    private static func readBatteryStatus() -> (hasBattery: Bool, percent: Int, isCharging: Bool, isOnAC: Bool) {
        guard let infoRef = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let listRef = IOPSCopyPowerSourcesList(infoRef)?.takeRetainedValue() as? [CFTypeRef] else {
            return (false, 100, false, true)
        }

        for ps in listRef {
            guard let desc = IOPSGetPowerSourceDescription(infoRef, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            let type = desc[kIOPSTypeKey as String] as? String
            if type == kIOPSInternalBatteryType as String {
                let current = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 0
                let maxCap = max(1, desc[kIOPSMaxCapacityKey as String] as? Int ?? 100)
                let percent = min(100, max(0, Int((Double(current) / Double(maxCap)) * 100.0)))
                let isCharging = desc[kIOPSIsChargingKey as String] as? Bool ?? false
                let state = desc[kIOPSPowerSourceStateKey as String] as? String ?? kIOPSACPowerValue as String
                let isOnAC = state == (kIOPSACPowerValue as String)
                return (true, percent, isCharging, isOnAC)
            }
        }
        return (false, 100, false, true)
    }

    private static func cTupleToString<T>(_ tuple: T) -> String {
        withUnsafeBytes(of: tuple) { raw in
            let bytes = raw.bindMemory(to: UInt8.self)
            var len = 0
            while len < bytes.count && bytes[len] != 0 {
                len += 1
            }
            return String(decoding: bytes.prefix(len), as: UTF8.self)
        }
    }
}
