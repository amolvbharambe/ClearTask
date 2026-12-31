import Foundation

struct ProcessIdentity: Hashable {
    let pid: Int32
    let startTimeSec: UInt64
    let startTimeUSec: UInt64
}

struct ProcessDeltaState {
    let identity: ProcessIdentity
    let cpuTotalNs: Double
    let diskReadBytes: UInt64
    let diskWriteBytes: UInt64
    let wakeups: UInt64
    let monotonicTimestamp: TimeInterval
}

struct ProcessDeltaResult {
    let cpuPercent: Double
    let diskReadBytesPerSec: Double
    let diskWriteBytesPerSec: Double
    let wakeupsPerSec: Double
    let wasResetForPIDReuse: Bool
    let wasFirstSample: Bool
}

struct NetworkCounters: Equatable {
    let inBytes: UInt64
    let outBytes: UInt64
}

struct NetworkDeltaResult {
    let inBytesPerSec: Double
    let outBytesPerSec: Double
    let matchedInterfaces: Int
    let skippedResetCount: Int
}

struct NetworkInterfaceStats: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let label: String
    let isVirtualVPN: Bool
    let inBytesPerSec: Double
    let outBytesPerSec: Double
    let totalInBytes: UInt64
    let totalOutBytes: UInt64
    let hadCounterReset: Bool
}

enum LivePowerSourceMode: String, CaseIterable, Identifiable {
    case liveSystem = "Live System (1s • AppleSMC PSTR)"
    case liveChip = "Live Chip (1–2s • IOReport)"
    case standard = "System Load (~60s AC • Standard)"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .liveSystem: return "Live SMC"
        case .liveChip: return "Chip"
        case .standard: return "Standard"
        }
    }

    static var defaultForCurrentArch: LivePowerSourceMode {
        #if arch(arm64)
        return .liveSystem
        #else
        return .standard
        #endif
    }
}

struct SMCPowerReading: Equatable {
    var systemTotalWatts: Double? = nil // PSTR
    var dcInWatts: Double? = nil        // PDTR
    var updatedAt: Date = Date()

    var isAvailable: Bool {
        (systemTotalWatts ?? 0) > 0.01 || (dcInWatts ?? 0) > 0.01
    }
}

enum EnergyRail: Equatable {
    case cpu, gpu, ane, dram
}

struct ChipPowerReading: Equatable {
    var cpuWatts: Double = 0
    var gpuWatts: Double = 0
    var aneWatts: Double = 0
    var dramWatts: Double? = nil
    var sampleIntervalSeconds: Double = 0
    var updatedAt: Date = Date()

    /// True when macOS zero-restricts mJ CPU/ANE/DRAM IOReport channels (seen on M4 / macOS 27+ without sudo).
    var isCPURestricted: Bool {
        cpuWatts <= 0.001 && aneWatts <= 0.001 && (dramWatts ?? 0) <= 0.001
    }

    /// True when only the nJ GPU Energy counter is updating live while CPU/ANE/DRAM are zero-restricted.
    var isGPUOnlyRestricted: Bool {
        isCPURestricted && gpuWatts > 0.001
    }

    /// Combined Apple Silicon compute power (CPU + GPU + ANE — lower than whole-Mac System Load).
    var totalSoCWatts: Double {
        cpuWatts + gpuWatts + aneWatts
    }
}

struct LivePowerReading: Equatable {
    var isAvailable: Bool = false
    var systemLoadWatts: Double? = nil
    var adapterInputWatts: Double? = nil
    var batteryWatts: Double? = nil // + charging, - discharging
    var adapterRatedWatts: Int? = nil
    var voltageMilliVolts: Int? = nil
    var amperageMilliAmps: Int64? = nil
    var timeRemainingMinutes: Int? = nil
    var isExternalConnected: Bool = false
    var isCharging: Bool = false
    var sourceLabel: String = "Unavailable"
    var lastUpdatedAt: Date? = nil
    var chipPower: ChipPowerReading? = nil
    var chipPowerStatusNote: String = ""
    var smcPower: SMCPowerReading? = nil

    /// Best single whole-Mac wattage figure from AppleSmartBattery (never invents numbers).
    var primaryWatts: Double? {
        if let load = systemLoadWatts, load > 0 { return load }
        if let bw = batteryWatts, abs(bw) > 0.05 { return abs(bw) }
        if let inp = adapterInputWatts, inp > 0 { return inp }
        return nil
    }

    /// Best single display wattage based on user's chosen source:
    /// - `.liveSystem`: AppleSMC PSTR (1s live) -> AppleSmartBattery fallback
    /// - `.liveChip`: IOReport CPU+GPU+ANE (when not zero-restricted) -> AppleSMC PSTR fallback -> AppleSmartBattery
    /// - `.standard`: AppleSmartBattery only (~60s batch on AC)
    func displayPrimaryWatts(mode: LivePowerSourceMode) -> Double? {
        switch mode {
        case .liveSystem:
            if let smcW = smcPower?.systemTotalWatts, smcW > 0.01 { return smcW }
            return primaryWatts
        case .liveChip:
            if let chip = chipPower, !chip.isCPURestricted, chip.totalSoCWatts > 0.01 {
                return chip.totalSoCWatts
            }
            if let smcW = smcPower?.systemTotalWatts, smcW > 0.01 { return smcW }
            return primaryWatts
        case .standard:
            return primaryWatts
        }
    }

    /// Returns true when the headline watt value comes from AppleSMC PSTR (live 1s whole-Mac watts).
    func isShowingLiveSMC(mode: LivePowerSourceMode) -> Bool {
        guard mode != .standard, let smcW = smcPower?.systemTotalWatts, smcW > 0.01 else { return false }
        if mode == .liveChip, let chip = chipPower, !chip.isCPURestricted, chip.totalSoCWatts > 0.01 {
            return false
        }
        return true
    }

    /// Returns true when the displayed headline watt value comes from full live IOReport CPU+GPU+ANE.
    func isShowingLiveChip(mode: LivePowerSourceMode) -> Bool {
        mode == .liveChip && chipPower.map { !$0.isCPURestricted && $0.totalSoCWatts > 0.01 } == true
    }

    /// Returns true when Live Chip is preferred, CPU/ANE/DRAM are restricted to 0, yet GPU nJ is live.
    func isShowingLiveGPUOnly(mode: LivePowerSourceMode) -> Bool {
        mode == .liveChip && chipPower?.isGPUOnlyRestricted == true
    }

    /// Friendly label matching the active wattage source.
    func displaySourceLabel(mode: LivePowerSourceMode) -> String {
        if isShowingLiveChip(mode: mode) { return "Live Chip (CPU+GPU+ANE)" }
        if isShowingLiveSMC(mode: mode) { return "Live System (SMC PSTR)" }
        return sourceLabel
    }
}

enum DataFreshness: String {
    case calibrating = "Calibrating"
    case live = "Live"
    case aging = "Delayed"
    case stale = "Stale"
    case paused = "Paused"
}

enum TelemetryMath {
    /// Computes CPU %, Disk R/W rate, and Wakeups/sec while guarding against:
    /// - PID reuse (different start time for the same PID)
    /// - Very short sampling windows (dt <= 0.2s)
    /// - Non-monotonic counter resets / wraps
    static func computeProcessDelta(
        previous: ProcessDeltaState?,
        currentIdentity: ProcessIdentity,
        currentCPUTotalNs: Double,
        currentDiskReadBytes: UInt64,
        currentDiskWriteBytes: UInt64,
        currentWakeups: UInt64,
        nowMonotonic: TimeInterval
    ) -> ProcessDeltaResult {
        guard let prev = previous else {
            return ProcessDeltaResult(
                cpuPercent: 0,
                diskReadBytesPerSec: 0,
                diskWriteBytesPerSec: 0,
                wakeupsPerSec: 0,
                wasResetForPIDReuse: false,
                wasFirstSample: true
            )
        }

        // If the kernel reused this PID for a brand-new process, reset deltas cleanly.
        if prev.identity.startTimeSec != currentIdentity.startTimeSec ||
           prev.identity.startTimeUSec != currentIdentity.startTimeUSec {
            return ProcessDeltaResult(
                cpuPercent: 0,
                diskReadBytesPerSec: 0,
                diskWriteBytesPerSec: 0,
                wakeupsPerSec: 0,
                wasResetForPIDReuse: true,
                wasFirstSample: true
            )
        }

        let dt = nowMonotonic - prev.monotonicTimestamp
        guard dt > 0.2 else {
            return ProcessDeltaResult(
                cpuPercent: 0,
                diskReadBytesPerSec: 0,
                diskWriteBytesPerSec: 0,
                wakeupsPerSec: 0,
                wasResetForPIDReuse: false,
                wasFirstSample: false
            )
        }

        let cpuPct: Double
        if currentCPUTotalNs >= prev.cpuTotalNs {
            cpuPct = ((currentCPUTotalNs - prev.cpuTotalNs) / (dt * 1_000_000_000.0)) * 100.0
        } else {
            cpuPct = 0
        }

        let readRate = currentDiskReadBytes >= prev.diskReadBytes
            ? Double(currentDiskReadBytes - prev.diskReadBytes) / dt
            : 0

        let writeRate = currentDiskWriteBytes >= prev.diskWriteBytes
            ? Double(currentDiskWriteBytes - prev.diskWriteBytes) / dt
            : 0

        let wakeupRate = currentWakeups >= prev.wakeups
            ? Double(currentWakeups - prev.wakeups) / dt
            : 0

        return ProcessDeltaResult(
            cpuPercent: cpuPct,
            diskReadBytesPerSec: readRate,
            diskWriteBytesPerSec: writeRate,
            wakeupsPerSec: wakeupRate,
            wasResetForPIDReuse: false,
            wasFirstSample: false
        )
    }

    /// Computes network throughput PER interface name so connecting/disconnecting Wi-Fi,
    /// Ethernet, or a VPN interface never causes fake drops or counter-reset spikes.
    static func computeNetworkDelta(
        previous: [String: NetworkCounters],
        current: [String: NetworkCounters],
        dt: TimeInterval
    ) -> NetworkDeltaResult {
        guard dt > 0.2, !previous.isEmpty else {
            return NetworkDeltaResult(inBytesPerSec: 0, outBytesPerSec: 0, matchedInterfaces: 0, skippedResetCount: 0)
        }

        var totalIn: Double = 0
        var totalOut: Double = 0
        var matched = 0
        var skippedResets = 0

        for (name, nowCounters) in current {
            guard let prevCounters = previous[name] else {
                // Brand-new interface appeared on this tick; start tracking without inventing a spike
                continue
            }
            matched += 1
            if nowCounters.inBytes >= prevCounters.inBytes {
                totalIn += Double(nowCounters.inBytes - prevCounters.inBytes)
            } else {
                skippedResets += 1
            }
            if nowCounters.outBytes >= prevCounters.outBytes {
                totalOut += Double(nowCounters.outBytes - prevCounters.outBytes)
            } else {
                skippedResets += 1
            }
        }

        return NetworkDeltaResult(
            inBytesPerSec: totalIn / dt,
            outBytesPerSec: totalOut / dt,
            matchedInterfaces: matched,
            skippedResetCount: skippedResets
        )
    }

    /// Evaluates visible data-quality status so stale readings are never shown as fresh zeros.
    static func evaluateFreshness(
        lastSampleDate: Date?,
        refreshInterval: TimeInterval,
        isPaused: Bool,
        isCalibrating: Bool,
        now: Date = Date()
    ) -> DataFreshness {
        if isPaused { return .paused }
        guard let last = lastSampleDate else { return .calibrating }
        if isCalibrating { return .calibrating }

        let age = max(0, now.timeIntervalSince(last))
        let agingThreshold = max(6.0, refreshInterval * 2.5)
        let staleThreshold = max(15.0, refreshInterval * 6.0)

        if age >= staleThreshold { return .stale }
        if age >= agingThreshold { return .aging }
        return .live
    }

    /// Fallback memory pressure classification when kern.memorystatus_vm_pressure_level is unavailable.
    /// Returns: 0 = calm, 1 = busy, 2 = heavy
    static func fallbackMemoryPressureRank(usedBytes: UInt64, totalBytes: UInt64) -> Int {
        guard totalBytes > 0 else { return 0 }
        let ratio = Double(usedBytes) / Double(totalBytes)
        if ratio >= 0.88 { return 2 }
        if ratio >= 0.72 { return 1 }
        return 0
    }

    /// Pure Quiet Hours window test supporting overnight ranges (e.g. 22:00 → 07:00).
    static func isInQuietHours(
        nowMinutes: Int,
        startMinutes: Int,
        endMinutes: Int,
        enabled: Bool
    ) -> Bool {
        guard enabled else { return false }
        if startMinutes == endMinutes { return false }
        if startMinutes < endMinutes {
            return nowMinutes >= startMinutes && nowMinutes < endMinutes
        } else {
            return nowMinutes >= startMinutes || nowMinutes < endMinutes
        }
    }

    /// Computes effective monitoring interval when Auto-Slow is enabled.
    /// Keeps base speed whenever High-Usage Alerts are ON so alerts stay responsive.
    static func effectiveRefreshInterval(
        baseInterval: TimeInterval,
        autoSlowEnabled: Bool,
        alertsEnabled: Bool,
        windowVisible: Bool,
        lowBattery: Bool
    ) -> TimeInterval {
        let base = max(1.0, baseInterval)
        guard autoSlowEnabled, !alertsEnabled else { return base }
        if !windowVisible || lowBattery {
            return max(5.0, base)
        }
        return base
    }

    /// Computes live hardware wattage from AppleSmartBattery fields (zero sudo).
    /// Guards against macOS unsigned 64-bit amperage wraparound and TimeRemaining=65535 sentinel.
    static func computeLivePower(
        voltageMilliVolts: Int?,
        amperageMilliAmps: Int64?,
        telemetrySystemLoadMW: Int64?,
        telemetrySystemPowerInMW: Int64?,
        telemetryBatteryPowerMW: Int64?,
        adapterRatedWatts: Int?,
        timeRemainingMinutes: Int?,
        isExternalConnected: Bool,
        isCharging: Bool,
        lastUpdatedEpochSeconds: TimeInterval? = nil
    ) -> LivePowerReading {
        let sysLoadW: Double? = telemetrySystemLoadMW.flatMap { $0 >= 0 ? Double($0) / 1000.0 : nil }
        let inputW: Double? = telemetrySystemPowerInMW.flatMap { $0 >= 0 ? Double($0) / 1000.0 : nil }
        let battW: Double? = {
            if let mw = telemetryBatteryPowerMW {
                return Double(mw) / 1000.0
            }
            if let mv = voltageMilliVolts, mv > 0, let ma = amperageMilliAmps {
                return (Double(mv) * Double(ma)) / 1_000_000.0
            }
            return nil
        }()

        let validTimeRemaining: Int? = {
            guard let t = timeRemainingMinutes, t > 0, t < 65_535 else { return nil }
            return t
        }()

        let available = (sysLoadW != nil) || (inputW != nil) || (battW != nil) || (adapterRatedWatts != nil)
        let source: String
        if let load = sysLoadW, load > 0 {
            source = "System Load (Measured)"
        } else if battW != nil {
            source = "Battery Flow (Measured)"
        } else if inputW != nil {
            source = "Adapter Input (Measured)"
        } else {
            source = "Unavailable"
        }

        let lastUpdated: Date? = {
            guard let epoch = lastUpdatedEpochSeconds, epoch > 1_000_000_000 else { return nil }
            return Date(timeIntervalSince1970: epoch)
        }()

        return LivePowerReading(
            isAvailable: available,
            systemLoadWatts: sysLoadW,
            adapterInputWatts: inputW,
            batteryWatts: battW,
            adapterRatedWatts: adapterRatedWatts,
            voltageMilliVolts: voltageMilliVolts,
            amperageMilliAmps: amperageMilliAmps,
            timeRemainingMinutes: validTimeRemaining,
            isExternalConnected: isExternalConnected,
            isCharging: isCharging,
            sourceLabel: source,
            lastUpdatedAt: lastUpdated
        )
    }

    /// Compact age string for when macOS last published AppleSmartBattery power telemetry.
    static func powerAgeShort(lastUpdatedAt: Date?, now: Date = Date()) -> String {
        guard let ts = lastUpdatedAt else { return "" }
        let age = max(0, Int(now.timeIntervalSince(ts)))
        if age < 5 { return "just now" }
        if age < 120 { return "\(age)s ago" }
        let mins = age / 60
        return "\(mins)m ago"
    }

    /// Plain-English freshness note explaining AppleSmartBattery's ~60s AC batch cadence.
    static func powerFreshnessLabel(lastUpdatedAt: Date?, now: Date = Date(), isOnACPower: Bool) -> String {
        let short = powerAgeShort(lastUpdatedAt: lastUpdatedAt, now: now)
        guard !short.isEmpty else { return "" }
        if isOnACPower {
            return "macOS updated \(short) (~60s batch on AC)"
        }
        return "macOS updated \(short)"
    }

    /// Friendly default network interface label when NWPathMonitor doesn't provide one.
    static func classifyNetworkInterface(_ name: String) -> (label: String, isVirtualVPN: Bool) {
        if name.hasPrefix("utun") || name.hasPrefix("ipsec") || name.hasPrefix("ppp") {
            return ("VPN / Tunnel", true)
        }
        if name.hasPrefix("pdp_ip") {
            return ("Cellular / Hotspot", false)
        }
        if name == "en0" {
            return ("Wi-Fi / Primary", false)
        }
        if name.hasPrefix("en") {
            return ("Ethernet / Network", false)
        }
        return ("Other", false)
    }

    /// Computes per-interface Download/Upload rates separately AND returns physical-only totals
    /// so VPN tunnels (utun*) are shown independently without double-counting traffic.
    static func computeNetworkInterfaceDeltas(
        previous: [String: NetworkCounters],
        current: [String: NetworkCounters],
        dt: TimeInterval,
        knownLabels: [String: String] = [:]
    ) -> (total: NetworkDeltaResult, interfaces: [NetworkInterfaceStats]) {
        var totalIn: Double = 0
        var totalOut: Double = 0
        var matchedPhysical = 0
        var skippedResets = 0
        var items: [NetworkInterfaceStats] = []

        for name in current.keys.sorted() {
            guard let nowCounters = current[name] else { continue }
            let info = classifyNetworkInterface(name)
            let label = knownLabels[name] ?? info.label

            var inRate: Double = 0
            var outRate: Double = 0
            var hadReset = false

            if dt > 0.2, let prevCounters = previous[name] {
                if !info.isVirtualVPN { matchedPhysical += 1 }
                if nowCounters.inBytes >= prevCounters.inBytes {
                    let dIn = Double(nowCounters.inBytes - prevCounters.inBytes)
                    inRate = dIn / dt
                    if !info.isVirtualVPN { totalIn += dIn }
                } else {
                    hadReset = true
                    skippedResets += 1
                }
                if nowCounters.outBytes >= prevCounters.outBytes {
                    let dOut = Double(nowCounters.outBytes - prevCounters.outBytes)
                    outRate = dOut / dt
                    if !info.isVirtualVPN { totalOut += dOut }
                } else {
                    hadReset = true
                    skippedResets += 1
                }
            }

            items.append(
                NetworkInterfaceStats(
                    name: name,
                    label: label,
                    isVirtualVPN: info.isVirtualVPN,
                    inBytesPerSec: inRate,
                    outBytesPerSec: outRate,
                    totalInBytes: nowCounters.inBytes,
                    totalOutBytes: nowCounters.outBytes,
                    hadCounterReset: hadReset
                )
            )
        }

        // Order physical interfaces first (busiest first), then VPN tunnels
        items.sort { a, b in
            if a.isVirtualVPN != b.isVirtualVPN { return !a.isVirtualVPN && b.isVirtualVPN }
            let aRate = a.inBytesPerSec + a.outBytesPerSec
            let bRate = b.inBytesPerSec + b.outBytesPerSec
            if abs(aRate - bRate) > 100 { return aRate > bRate }
            return a.name < b.name
        }

        let safeDt = max(0.2001, dt)
        let total = NetworkDeltaResult(
            inBytesPerSec: dt > 0.2 ? totalIn / safeDt : 0,
            outBytesPerSec: dt > 0.2 ? totalOut / safeDt : 0,
            matchedInterfaces: matchedPhysical,
            skippedResetCount: skippedResets
        )
        return (total, items)
    }

    /// Picks reliable free-space bytes for APFS and non-APFS volumes (FAT32/exFAT/DMG).
    /// Some non-APFS mounts return 0 (not nil) for volumeAvailableCapacityForImportantUsage.
    static func pickVolumeFreeBytes(importantUsage: Int64?, basicAvailable: Int64?) -> UInt64 {
        if let important = importantUsage, important > 0 {
            return UInt64(important)
        }
        if let basic = basicAvailable, basic > 0 {
            return UInt64(basic)
        }
        return 0
    }

    /// Matches ONLY top-level IOReport "Energy Model" rails so sub-clusters (ECPU/PCPU/GPU0) are never double-counted.
    static func classifyIOReportEnergyChannel(name: String) -> EnergyRail? {
        switch name.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "CPU Energy": return .cpu
        case "GPU Energy": return .gpu
        case "ANE", "ANE Energy": return .ane
        case "DRAM", "DRAM Energy": return .dram
        default: return nil
        }
    }

    /// Converts an IOReport energy delta into Watts (J/s), guarding against counter wraps and bad intervals.
    static func energyDeltaToWatts(value: Int64, unitLabel: String, dt: TimeInterval) -> Double? {
        guard value >= 0, dt > 0.2, dt <= 120.0 else { return nil }
        let unit = unitLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let joules: Double
        switch unit {
        case "nJ": joules = Double(value) / 1_000_000_000.0
        case "uJ", "µJ": joules = Double(value) / 1_000_000.0
        case "mJ": joules = Double(value) / 1_000.0
        case "J": joules = Double(value)
        default: return nil
        }
        let watts = joules / dt
        guard watts.isFinite, watts >= 0, watts <= 400.0 else { return nil }
        return watts
    }

    /// Builds a validated live chip reading when at least one compute rail (CPU/GPU/ANE) is reported.
    static func buildChipPowerReading(
        cpuWatts: Double?,
        gpuWatts: Double?,
        aneWatts: Double?,
        dramWatts: Double?,
        dt: TimeInterval,
        now: Date = Date()
    ) -> ChipPowerReading? {
        guard dt > 0.2, dt <= 120.0 else { return nil }
        guard cpuWatts != nil || gpuWatts != nil || aneWatts != nil else { return nil }
        return ChipPowerReading(
            cpuWatts: max(0, cpuWatts ?? 0),
            gpuWatts: max(0, gpuWatts ?? 0),
            aneWatts: max(0, aneWatts ?? 0),
            dramWatts: dramWatts.map { max(0, $0) },
            sampleIntervalSeconds: dt,
            updatedAt: now
        )
    }

    /// Decodes a little-endian IEEE 754 `flt ` AppleSMC power reading (e.g. PSTR / PDTR) into Watts.
    static func decodeSMCFloatWatts(bytes: [UInt8], dataType: String) -> Double? {
        guard dataType == "flt ", bytes.count == 4 else { return nil }
        let bits = UInt32(bytes[0])
            | (UInt32(bytes[1]) << 8)
            | (UInt32(bytes[2]) << 16)
            | (UInt32(bytes[3]) << 24)
        let watts = Double(Float(bitPattern: bits))
        guard watts.isFinite, watts > 0.01, watts <= 400.0 else { return nil }
        return watts
    }
}
