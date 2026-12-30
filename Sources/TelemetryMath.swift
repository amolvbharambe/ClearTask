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

    /// Best single live wattage figure for display (never invents numbers).
    var primaryWatts: Double? {
        if let load = systemLoadWatts, load > 0 { return load }
        if let bw = batteryWatts, abs(bw) > 0.05 { return abs(bw) }
        if let inp = adapterInputWatts, inp > 0 { return inp }
        return nil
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
        isCharging: Bool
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
            sourceLabel: source
        )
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
}
