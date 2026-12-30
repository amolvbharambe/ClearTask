import Foundation

enum HistoryRange: String, CaseIterable, Identifiable {
    case live2m = "2 min"
    case min15 = "15 min"
    case hour1 = "1 hour"
    case hour24 = "24 hours"

    var id: String { rawValue }

    var maxWindowSeconds: TimeInterval {
        switch self {
        case .live2m: return 120
        case .min15: return 15 * 60
        case .hour1: return 60 * 60
        case .hour24: return 24 * 60 * 60
        }
    }

    var bucketSeconds: TimeInterval {
        switch self {
        case .live2m: return 2
        case .min15: return 10
        case .hour1: return 30
        case .hour24: return 600
        }
    }

    var maxSamples: Int {
        switch self {
        case .live2m: return 60
        case .min15: return 90
        case .hour1: return 120
        case .hour24: return 144
        }
    }
}

struct TimelinePoint: Identifiable {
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

    init(
        timestamp: Date,
        cpuUser: Double,
        cpuSystem: Double,
        cpuTotal: Double,
        memoryUsedPercent: Double,
        swapUsedMB: Double,
        diskReadKBps: Double,
        diskWriteKBps: Double,
        netInKBps: Double,
        netOutKBps: Double,
        systemPowerWatts: Double? = nil
    ) {
        self.timestamp = timestamp
        self.cpuUser = cpuUser
        self.cpuSystem = cpuSystem
        self.cpuTotal = cpuTotal
        self.memoryUsedPercent = memoryUsedPercent
        self.swapUsedMB = swapUsedMB
        self.diskReadKBps = diskReadKBps
        self.diskWriteKBps = diskWriteKBps
        self.netInKBps = netInKBps
        self.netOutKBps = netOutKBps
        self.systemPowerWatts = systemPowerWatts
    }
}

/// Low-memory rolling timeline keeping 4 resolutions simultaneously in RAM.
final class MultiRangeHistoryBuffer {
    private(set) var live2m: [TimelinePoint] = []
    private(set) var min15: [TimelinePoint] = []
    private(set) var hour1: [TimelinePoint] = []
    private(set) var hour24: [TimelinePoint] = []
    private(set) var firstRecordedAt: Date?

    func append(_ point: TimelinePoint) {
        if firstRecordedAt == nil {
            firstRecordedAt = point.timestamp
        }
        appendTo(&live2m, point: point, range: .live2m, merge: false)
        appendTo(&min15, point: point, range: .min15, merge: true)
        appendTo(&hour1, point: point, range: .hour1, merge: true)
        appendTo(&hour24, point: point, range: .hour24, merge: true)
    }

    func points(for range: HistoryRange) -> [TimelinePoint] {
        switch range {
        case .live2m: return live2m
        case .min15: return min15
        case .hour1: return hour1
        case .hour24: return hour24
        }
    }

    func clear() {
        live2m.removeAll()
        min15.removeAll()
        hour1.removeAll()
        hour24.removeAll()
        firstRecordedAt = nil
    }

    func preloadHour24(_ points: [TimelinePoint]) {
        guard !points.isEmpty else { return }
        hour24 = Array(points.suffix(HistoryRange.hour24.maxSamples))
        if let first = hour24.first {
            if let existing = firstRecordedAt {
                firstRecordedAt = min(existing, first.timestamp)
            } else {
                firstRecordedAt = first.timestamp
            }
        }
    }

    func recordingElapsedSeconds(now: Date = Date()) -> TimeInterval {
        guard let start = firstRecordedAt else { return 0 }
        return max(0, now.timeIntervalSince(start))
    }

    private func appendTo(_ array: inout [TimelinePoint], point: TimelinePoint, range: HistoryRange, merge: Bool) {
        if merge, let last = array.last, point.timestamp.timeIntervalSince(last.timestamp) < range.bucketSeconds {
            // Running average into current bucket (keeps peaks smooth & memory tiny)
            let mergedPower: Double? = {
                switch (last.systemPowerWatts, point.systemPowerWatts) {
                case let (a?, b?): return (a * 0.7) + (b * 0.3)
                case let (nil, b?): return b
                case let (a?, nil): return a
                case (nil, nil): return nil
                }
            }()
            let merged = TimelinePoint(
                timestamp: point.timestamp,
                cpuUser: (last.cpuUser * 0.7) + (point.cpuUser * 0.3),
                cpuSystem: (last.cpuSystem * 0.7) + (point.cpuSystem * 0.3),
                cpuTotal: (last.cpuTotal * 0.7) + (point.cpuTotal * 0.3),
                memoryUsedPercent: (last.memoryUsedPercent * 0.7) + (point.memoryUsedPercent * 0.3),
                swapUsedMB: max(last.swapUsedMB, point.swapUsedMB),
                diskReadKBps: (last.diskReadKBps * 0.7) + (point.diskReadKBps * 0.3),
                diskWriteKBps: (last.diskWriteKBps * 0.7) + (point.diskWriteKBps * 0.3),
                netInKBps: (last.netInKBps * 0.7) + (point.netInKBps * 0.3),
                netOutKBps: (last.netOutKBps * 0.7) + (point.netOutKBps * 0.3),
                systemPowerWatts: mergedPower
            )
            array[array.count - 1] = merged
        } else {
            array.append(point)
            if array.count > range.maxSamples {
                array.removeFirst(array.count - range.maxSamples)
            }
        }
    }
}

struct HealthComponentScore: Identifiable {
    let id: String
    let label: String
    let score: Int
    let weightPercent: Int
    let statusRank: Int // 0 = calm, 1 = busy, 2 = heavy
    let detail: String
    let helpKey: String
}

struct HealthScoreReport {
    var overallScore: Int = 100
    var previousScore: Int? = nil
    var deltaFromPrevious: Int? = nil
    var statusRank: Int = 0 // 0 calm, 1 busy, 2 heavy
    var verdictLabel: String = "Calibrating"
    var headline: String = "Checking your Mac..."
    var explanation: String = "Gathering baseline readings before scoring."
    var topDragFactor: String? = nil
    var dataConfidence: String = "Low"
    var confidenceNote: String = "Calibrating live readings."
    var components: [HealthComponentScore] = []
}

struct HealthScoreInput {
    let isCalibrating: Bool
    let totalCPUPercent: Double
    let memoryPressureRank: Int // 0 calm, 1 busy, 2 heavy
    let memoryUsedPercent: Double
    let swapUsedBytes: UInt64
    let diskFreeBytes: UInt64
    let thermalRank: Int // 0 nominal, 1 fair, 2 serious/critical
    let hasBattery: Bool
    let isOnACPower: Bool
    let batteryPercent: Int
    let uptimeSeconds: TimeInterval
    let topAppName: String?
    let previousScore: Int?
    let diskDataAvailable: Bool
    let unreadableProcessCount: Int

    init(
        isCalibrating: Bool,
        totalCPUPercent: Double,
        memoryPressureRank: Int,
        memoryUsedPercent: Double,
        swapUsedBytes: UInt64,
        diskFreeBytes: UInt64,
        thermalRank: Int,
        hasBattery: Bool,
        isOnACPower: Bool,
        batteryPercent: Int,
        uptimeSeconds: TimeInterval,
        topAppName: String?,
        previousScore: Int?,
        diskDataAvailable: Bool = true,
        unreadableProcessCount: Int = 0
    ) {
        self.isCalibrating = isCalibrating
        self.totalCPUPercent = totalCPUPercent
        self.memoryPressureRank = memoryPressureRank
        self.memoryUsedPercent = memoryUsedPercent
        self.swapUsedBytes = swapUsedBytes
        self.diskFreeBytes = diskFreeBytes
        self.thermalRank = thermalRank
        self.hasBattery = hasBattery
        self.isOnACPower = isOnACPower
        self.batteryPercent = batteryPercent
        self.uptimeSeconds = uptimeSeconds
        self.topAppName = topAppName
        self.previousScore = previousScore
        self.diskDataAvailable = diskDataAvailable
        self.unreadableProcessCount = unreadableProcessCount
    }
}

struct BaselineComparison {
    let hasBaseline: Bool
    let baselineSampleCount: Int
    let baselineCPUPercent: Double
    let currentCPUPercent: Double
    let baselineMemoryPercent: Double
    let currentMemoryPercent: Double
    let baselineDiskKBps: Double
    let currentDiskKBps: Double
    let headline: String
    let explanation: String
    let recommendation: String

    var cpuDeltaPoints: Double { currentCPUPercent - baselineCPUPercent }
    var memoryDeltaPoints: Double { currentMemoryPercent - baselineMemoryPercent }
    var diskDeltaKBps: Double { currentDiskKBps - baselineDiskKBps }
}

struct AppBehaviorProfile: Identifiable {
    let id: String // groupKey
    var displayName: String
    var sampleCount: Int
    var averageCPUPercent: Double
    var peakCPUPercent: Double
    var averageMemoryBytes: UInt64
    var peakMemoryBytes: UInt64
    var averageEnergyScore: Double
    var sustainedHighCPUSamples: Int
    var firstSeen: Date
    var lastSeen: Date
    var latestCPUPercent: Double
    var latestMemoryBytes: UInt64
    var latestHelperCount: Int
    var isUnusualNow: Bool
    var unusualReason: String?
    // Release 2.3.0 richer profile intelligence
    var averageDiskBytesPerSec: Double = 0
    var peakDiskBytesPerSec: Double = 0
    var averageWakeupsPerSec: Double = 0
    var runtimeSeconds: TimeInterval = 0
    var sustainedHighMemorySamples: Int = 0
    var calmNotice: String? = nil
}

struct VerificationSnapshotData {
    let targetAppName: String
    let actionLabel: String
    let startedAt: Date
    let watchDurationSeconds: TimeInterval
    let beforeCPUPercent: Double
    let beforeMemoryPercent: Double
    let beforePressureRank: Int
    let beforeSwapBytes: UInt64
}

enum VerificationOutcome: String {
    case watching = "Watching"
    case improved = "Improved"
    case slightlyImproved = "Slightly Improved"
    case noChange = "No Clear Change Yet"
}

struct VerificationEvaluation {
    let outcome: VerificationOutcome
    let remainingSeconds: Int
    let cpuDeltaPoints: Double
    let memoryDeltaPoints: Double
    let pressureImproved: Bool
    let summary: String
    let isComplete: Bool
}

struct RootCauseAssessment: Identifiable {
    let id = UUID()
    let title: String
    let severityRank: Int // 0 calm, 1 busy, 2 heavy
    let confidence: String // Low / Medium / High
    let durationLabel: String
    let evidence: String
    let explanation: String
    let suggestion: String
    let relatedAppName: String?
    let relatedPID: Int32?
    let isProtected: Bool
    let helpKey: String
    var matchedSignals: [String] = []
    var observedAt: Date = Date()
}

enum IntelligenceEngine {
    static func clampScore(_ value: Double) -> Int {
        Int(max(0, min(100, value.rounded())))
    }

    static func computeHealthScore(input: HealthScoreInput) -> HealthScoreReport {
        if input.isCalibrating {
            return HealthScoreReport()
        }

        // 1. Processor Power (weight 30%)
        let cpuScoreDouble: Double
        if input.totalCPUPercent <= 30 {
            cpuScoreDouble = 100 - (input.totalCPUPercent * 0.35)
        } else if input.totalCPUPercent <= 65 {
            cpuScoreDouble = 89.5 - ((input.totalCPUPercent - 30) * 0.85)
        } else {
            cpuScoreDouble = max(5, 59.75 - ((input.totalCPUPercent - 65) * 1.5))
        }
        let cpuScore = clampScore(cpuScoreDouble)
        let cpuRank = cpuScore < 55 ? 2 : (cpuScore < 80 ? 1 : 0)

        // 2. Active Memory & Pressure (weight 30%)
        var memScoreDouble = 96.0
        switch input.memoryPressureRank {
        case 2: memScoreDouble = 28.0
        case 1: memScoreDouble = 68.0
        default: memScoreDouble = 98.0 - max(0, (input.memoryUsedPercent - 65.0) * 0.6)
        }
        let swapGB = Double(input.swapUsedBytes) / 1_073_741_824.0
        if swapGB > 1.0 {
            memScoreDouble -= min(22.0, (swapGB - 1.0) * 4.5)
        }
        let memScore = clampScore(memScoreDouble)
        let memRank = input.memoryPressureRank == 2 || memScore < 55 ? 2 : (input.memoryPressureRank == 1 || memScore < 80 ? 1 : 0)

        // 3. Free Storage (weight 15%)
        let freeGB = Double(input.diskFreeBytes) / 1_000_000_000.0
        let storageScoreDouble: Double
        if freeGB >= 35 {
            storageScoreDouble = 100
        } else if freeGB >= 20 {
            storageScoreDouble = 82 + ((freeGB - 20) / 15.0) * 18.0
        } else if freeGB >= 10 {
            storageScoreDouble = 52 + ((freeGB - 10) / 10.0) * 30.0
        } else {
            storageScoreDouble = max(10, (freeGB / 10.0) * 52.0)
        }
        let storageScore = clampScore(storageScoreDouble)
        let storageRank = freeGB < 10 ? 2 : (freeGB < 20 ? 1 : 0)

        // 4. Thermal State (weight 15%)
        let thermalScore: Int
        let thermalNote: String
        switch input.thermalRank {
        case 2:
            thermalScore = 30
            thermalNote = "Hot — macOS may slow down to cool itself"
        case 1:
            thermalScore = 72
            thermalNote = "Warm — normal under video calls or exports"
        default:
            thermalScore = 100
            thermalNote = "Cool (Nominal) — no throttling"
        }

        // 5. Power & Stability (weight 10%)
        var powerScoreDouble = 100.0
        var powerNoteParts: [String] = []
        if input.hasBattery && !input.isOnACPower && input.batteryPercent < 20 {
            powerScoreDouble -= input.batteryPercent < 10 ? 45 : 25
            powerNoteParts.append("Battery low (\(input.batteryPercent)%)")
        } else if input.hasBattery {
            powerNoteParts.append(input.isOnACPower ? "Plugged in (\(input.batteryPercent)%)" : "On battery (\(input.batteryPercent)%)")
        } else {
            powerNoteParts.append("AC desktop power")
        }
        let uptimeDays = input.uptimeSeconds / 86400.0
        // Keep healthy uptime gentle (long uptime alone does not mean broken health)
        if uptimeDays >= 21 {
            powerScoreDouble -= 8
            powerNoteParts.append("\(Int(uptimeDays))d uptime (restart hint)")
        } else if uptimeDays >= 14 {
            powerScoreDouble -= 4
            powerNoteParts.append("\(Int(uptimeDays))d uptime")
        } else {
            powerNoteParts.append("Restarted \(Int(uptimeDays))d ago")
        }
        let powerScore = clampScore(powerScoreDouble)
        let powerRank = powerScore < 55 ? 2 : (powerScore < 80 ? 1 : 0)

        var components: [HealthComponentScore] = [
            HealthComponentScore(
                id: "cpu",
                label: "Processor",
                score: cpuScore,
                weightPercent: 30,
                statusRank: cpuRank,
                detail: String(format: "%.0f%% total CPU used", input.totalCPUPercent),
                helpKey: "metric.cpu"
            ),
            HealthComponentScore(
                id: "memory",
                label: "Memory",
                score: memScore,
                weightPercent: 30,
                statusRank: memRank,
                detail: input.memoryPressureRank == 2 ? "Red pressure" : (input.memoryPressureRank == 1 ? "Yellow pressure" : "Green pressure"),
                helpKey: "metric.memory"
            )
        ]

        // Missing storage measurements are excluded instead of silently scoring 100
        if input.diskDataAvailable {
            components.append(
                HealthComponentScore(
                    id: "storage",
                    label: "Storage",
                    score: storageScore,
                    weightPercent: 15,
                    statusRank: storageRank,
                    detail: String(format: "%.1f GB free", freeGB),
                    helpKey: "metric.storage"
                )
            )
        }

        components.append(
            HealthComponentScore(
                id: "thermal",
                label: "Thermal",
                score: thermalScore,
                weightPercent: 15,
                statusRank: input.thermalRank,
                detail: thermalNote,
                helpKey: "metric.thermal"
            )
        )
        components.append(
            HealthComponentScore(
                id: "power",
                label: "Power & Uptime",
                score: powerScore,
                weightPercent: 10,
                statusRank: powerRank,
                detail: powerNoteParts.joined(separator: " • "),
                helpKey: "metric.uptime"
            )
        )

        // Renormalize weights cleanly if any metric was unavailable
        let activeWeight = max(1.0, Double(components.reduce(0) { $0 + $1.weightPercent }))
        let weightedSum = components.reduce(0.0) { $0 + (Double($1.score) * Double($1.weightPercent)) }
        let overall = clampScore(weightedSum / activeWeight)
        let rank = overall < 55 ? 2 : (overall < 80 ? 1 : 0)
        let verdict = rank == 2 ? "Heavy" : (rank == 1 ? "Busy" : "Calm")

        // Explicit data-confidence safeguard
        let confidence: String
        let confidenceNote: String
        if !input.diskDataAvailable && input.unreadableProcessCount > 25 {
            confidence = "Low"
            confidenceNote = "Storage reading unavailable and \(input.unreadableProcessCount) root/SIP processes restrict deep counters."
        } else if !input.diskDataAvailable {
            confidence = "Medium"
            confidenceNote = "Storage capacity unavailable — excluded from score instead of assuming healthy."
        } else if input.unreadableProcessCount > 120 {
            confidence = "Low"
            confidenceNote = "\(input.unreadableProcessCount) processes restricted detailed counters."
        } else if input.unreadableProcessCount > 25 {
            confidence = "Medium"
            confidenceNote = "All core Mac sensors live; \(input.unreadableProcessCount) root/SIP items restrict deep stats."
        } else {
            confidence = "High"
            confidenceNote = "All core Mac sensors live and measured directly."
        }

        let lowest = components.min(by: { $0.score < $1.score })
        let delta = input.previousScore.map { overall - $0 }

        let headline: String
        let explanation: String
        let appSuffix = input.topAppName.map { " \($0) is the largest user right now." } ?? ""

        if rank == 0 {
            headline = "Your Mac is healthy and running smoothly"
            if let d = delta, d >= 4 {
                explanation = "Score improved by +\(d) pts — memory pressure and processor load are calm.\(appSuffix)"
            } else if let d = delta, d <= -4 {
                explanation = "Score dipped \(d) pts, mainly from \(lowest?.label ?? "recent activity"), but still well inside the healthy range."
            } else {
                explanation = "Memory pressure is healthy, processor activity is calm, and thermals look normal.\(appSuffix)"
            }
        } else if rank == 1 {
            headline = "Your Mac is busy (\(lowest?.label ?? "workload"))"
            if let d = delta, abs(d) >= 4 {
                explanation = "Score moved \(d >= 0 ? "+\(d)" : "\(d)") pts. Biggest drag: \(lowest?.label ?? "CPU") (\(lowest?.detail ?? "")).\(appSuffix)"
            } else {
                explanation = "Biggest drag right now: \(lowest?.label ?? "workload") (\(lowest?.detail ?? "")).\(appSuffix)"
            }
        } else {
            headline = "Your Mac is under heavy strain"
            explanation = "Main bottleneck: \(lowest?.label ?? "resources") (\(lowest?.detail ?? "")). Open Explain My Mac to review safe steps.\(appSuffix)"
        }

        return HealthScoreReport(
            overallScore: overall,
            previousScore: input.previousScore,
            deltaFromPrevious: delta,
            statusRank: rank,
            verdictLabel: verdict,
            headline: headline,
            explanation: explanation,
            topDragFactor: lowest?.label,
            dataConfidence: confidence,
            confidenceNote: confidenceNote,
            components: components
        )
    }

    static func buildBaselineComparison(
        points: [TimelinePoint],
        currentCPU: Double,
        currentMemoryPercent: Double,
        currentDiskKBps: Double,
        topAppName: String?
    ) -> BaselineComparison {
        // Need at least 8 samples to compare an earlier window against right now
        guard points.count >= 8 else {
            return BaselineComparison(
                hasBaseline: false,
                baselineSampleCount: points.count,
                baselineCPUPercent: currentCPU,
                currentCPUPercent: currentCPU,
                baselineMemoryPercent: currentMemoryPercent,
                currentMemoryPercent: currentMemoryPercent,
                baselineDiskKBps: currentDiskKBps,
                currentDiskKBps: currentDiskKBps,
                headline: "Building your baseline (\(points.count)/8 readings)...",
                explanation: "Keep ClearTask open for ~20 seconds so it can compare right now against your earlier readings.",
                recommendation: "No action needed yet."
            )
        }

        let baselineSlice = points.prefix(max(4, points.count / 2))
        let count = Double(baselineSlice.count)
        let baseCPU = baselineSlice.reduce(0.0) { $0 + $1.cpuTotal } / count
        let baseMem = baselineSlice.reduce(0.0) { $0 + $1.memoryUsedPercent } / count
        let baseDisk = baselineSlice.reduce(0.0) { $0 + $1.diskReadKBps + $1.diskWriteKBps } / count

        let cpuDiff = currentCPU - baseCPU
        let memDiff = currentMemoryPercent - baseMem
        let appHint = topAppName.map { "\($0)" } ?? "an active app"

        if cpuDiff >= 20 {
            return BaselineComparison(
                hasBaseline: true,
                baselineSampleCount: baselineSlice.count,
                baselineCPUPercent: baseCPU,
                currentCPUPercent: currentCPU,
                baselineMemoryPercent: baseMem,
                currentMemoryPercent: currentMemoryPercent,
                baselineDiskKBps: baseDisk,
                currentDiskKBps: currentDiskKBps,
                headline: String(format: "Processor Power jumped +%.0f pts", cpuDiff),
                explanation: String(format: "Earlier baseline averaged %.0f%% CPU; right now it is %.0f%%.", baseCPU, currentCPU),
                recommendation: "Check \(appHint) before deciding whether to wait or gently quit it."
            )
        } else if cpuDiff <= -20 {
            return BaselineComparison(
                hasBaseline: true,
                baselineSampleCount: baselineSlice.count,
                baselineCPUPercent: baseCPU,
                currentCPUPercent: currentCPU,
                baselineMemoryPercent: baseMem,
                currentMemoryPercent: currentMemoryPercent,
                baselineDiskKBps: baseDisk,
                currentDiskKBps: currentDiskKBps,
                headline: String(format: "Processor Power calmed down (%.0f pts)", cpuDiff),
                explanation: String(format: "CPU dropped from %.0f%% earlier to %.0f%% now.", baseCPU, currentCPU),
                recommendation: "Things are settling down nicely — no further action needed."
            )
        } else if memDiff >= 10 {
            return BaselineComparison(
                hasBaseline: true,
                baselineSampleCount: baselineSlice.count,
                baselineCPUPercent: baseCPU,
                currentCPUPercent: currentCPU,
                baselineMemoryPercent: baseMem,
                currentMemoryPercent: currentMemoryPercent,
                baselineDiskKBps: baseDisk,
                currentDiskKBps: currentDiskKBps,
                headline: String(format: "Active Memory climbed +%.0f pts", memDiff),
                explanation: String(format: "Memory rose from %.0f%% earlier to %.0f%% now. Check Memory Pressure before acting.", baseMem, currentMemoryPercent),
                recommendation: "If Memory Pressure is Green, no action is needed. If Yellow/Red, close unused tabs in \(appHint)."
            )
        } else {
            return BaselineComparison(
                hasBaseline: true,
                baselineSampleCount: baselineSlice.count,
                baselineCPUPercent: baseCPU,
                currentCPUPercent: currentCPU,
                baselineMemoryPercent: baseMem,
                currentMemoryPercent: currentMemoryPercent,
                baselineDiskKBps: baseDisk,
                currentDiskKBps: currentDiskKBps,
                headline: "Steady compared to your earlier baseline",
                explanation: String(format: "CPU %.0f%% → %.0f%% • Memory %.0f%% → %.0f%%.", baseCPU, currentCPU, baseMem, currentMemoryPercent),
                recommendation: "Your Mac's workload is consistent with recent readings."
            )
        }
    }

    static func updateAppProfile(
        existing: AppBehaviorProfile?,
        groupKey: String,
        displayName: String,
        cpuPercent: Double,
        memoryBytes: UInt64,
        energyScore: Double,
        helperCount: Int,
        memoryPressureRank: Int,
        now: Date,
        diskBytesPerSec: Double = 0,
        wakeupsPerSec: Double = 0,
        runtimeSeconds: TimeInterval = 0
    ) -> AppBehaviorProfile {
        guard var profile = existing else {
            return AppBehaviorProfile(
                id: groupKey,
                displayName: displayName,
                sampleCount: 1,
                averageCPUPercent: cpuPercent,
                peakCPUPercent: cpuPercent,
                averageMemoryBytes: memoryBytes,
                peakMemoryBytes: memoryBytes,
                averageEnergyScore: energyScore,
                sustainedHighCPUSamples: cpuPercent >= 50 ? 1 : 0,
                firstSeen: now,
                lastSeen: now,
                latestCPUPercent: cpuPercent,
                latestMemoryBytes: memoryBytes,
                latestHelperCount: helperCount,
                isUnusualNow: false,
                unusualReason: nil,
                averageDiskBytesPerSec: diskBytesPerSec,
                peakDiskBytesPerSec: diskBytesPerSec,
                averageWakeupsPerSec: wakeupsPerSec,
                runtimeSeconds: runtimeSeconds,
                sustainedHighMemorySamples: memoryPressureRank >= 1 ? 1 : 0,
                calmNotice: nil
            )
        }

        let prevAvgCPU = profile.averageCPUPercent
        let prevAvgMem = profile.averageMemoryBytes
        let weight = min(Double(profile.sampleCount), 40.0)
        let newCount = profile.sampleCount + 1

        profile.displayName = displayName
        profile.sampleCount = newCount
        profile.averageCPUPercent = ((prevAvgCPU * weight) + cpuPercent) / (weight + 1.0)
        profile.peakCPUPercent = max(profile.peakCPUPercent, cpuPercent)
        profile.averageMemoryBytes = UInt64(((Double(prevAvgMem) * weight) + Double(memoryBytes)) / (weight + 1.0))
        profile.peakMemoryBytes = max(profile.peakMemoryBytes, memoryBytes)
        profile.averageEnergyScore = ((profile.averageEnergyScore * weight) + energyScore) / (weight + 1.0)
        profile.averageDiskBytesPerSec = ((profile.averageDiskBytesPerSec * weight) + diskBytesPerSec) / (weight + 1.0)
        profile.peakDiskBytesPerSec = max(profile.peakDiskBytesPerSec, diskBytesPerSec)
        profile.averageWakeupsPerSec = ((profile.averageWakeupsPerSec * weight) + wakeupsPerSec) / (weight + 1.0)
        profile.runtimeSeconds = max(profile.runtimeSeconds, runtimeSeconds)
        profile.sustainedHighCPUSamples = cpuPercent >= 45 ? profile.sustainedHighCPUSamples + 1 : 0
        profile.sustainedHighMemorySamples = memoryPressureRank >= 1 && memoryBytes > prevAvgMem &+ 150_000_000
            ? profile.sustainedHighMemorySamples + 1
            : 0
        profile.lastSeen = now
        profile.latestCPUPercent = cpuPercent
        profile.latestMemoryBytes = memoryBytes
        profile.latestHelperCount = helperCount

        // Flag unusual only compared against the app's own history (never raw high RAM under green pressure!)
        var unusual = false
        var reason: String? = nil
        var calmNotice: String? = nil
        if profile.sampleCount >= 6 {
            let memGrewSharply = Double(memoryBytes) >= Double(prevAvgMem) * 1.35 &&
                memoryBytes > prevAvgMem &+ 300_000_000

            if cpuPercent >= 45 && cpuPercent >= (prevAvgCPU + 30) && cpuPercent >= max(1.0, prevAvgCPU * 2.0) {
                unusual = true
                reason = String(format: "CPU %.0f%% is far above its usual %.0f%% average", cpuPercent, prevAvgCPU)
            } else if memGrewSharply && memoryPressureRank >= 1 {
                unusual = true
                let addMB = Double(memoryBytes - prevAvgMem) / 1_048_576.0
                reason = String(format: "Memory grew +%.0f MB above its usual average while pressure is tight", addMB)
            } else if memGrewSharply && memoryPressureRank == 0 {
                // Honest calm explanation: high vs baseline, yet Green pressure => NO action needed!
                let addMB = Double(memoryBytes - prevAvgMem) / 1_048_576.0
                calmNotice = String(format: "%@ is using +%.0f MB more memory than its recent baseline. However, Memory Pressure remains Green — no immediate action is necessary.", displayName, addMB)
            }
        }
        profile.isUnusualNow = unusual
        profile.unusualReason = reason
        profile.calmNotice = calmNotice
        return profile
    }

    /// Correlates CPU, Memory Pressure, Disk I/O, and Thermal state per app so ClearTask
    /// only assigns High confidence when multiple signals or sustained duration agree.
    static func correlateSignals(
        appName: String,
        cpuPercent: Double,
        diskBytesPerSec: Double,
        memoryPressureRank: Int,
        thermalRank: Int,
        sustainedHighCPUSamples: Int,
        profileSampleCount: Int,
        unreadableProcessCount: Int
    ) -> (signals: [String], confidence: String, isSustained: Bool) {
        var signals: [String] = []
        let isSustained = sustainedHighCPUSamples >= 6

        if cpuPercent >= 45 {
            signals.append(isSustained ? "Sustained CPU" : "CPU Spike")
        }
        if diskBytesPerSec >= 15_000_000 {
            signals.append("High Disk I/O")
        }
        if memoryPressureRank >= 1 {
            signals.append(memoryPressureRank == 2 ? "Red Pressure" : "Yellow Pressure")
        }
        if thermalRank >= 1 {
            signals.append(thermalRank == 2 ? "Thermal Hot" : "Thermal Warm")
        }

        let restricted = unreadableProcessCount > 40
        let confidence: String
        if profileSampleCount < 4 {
            confidence = "Low"
        } else if (signals.count >= 2 && isSustained && !restricted) || (signals.count >= 3 && !restricted) {
            confidence = "High"
        } else if signals.count >= 2 || isSustained {
            confidence = "Medium"
        } else {
            confidence = "Low"
        }

        return (signals, confidence, isSustained)
    }

    static func evaluateVerification(
        session: VerificationSnapshotData,
        currentCPU: Double,
        currentMemoryPercent: Double,
        currentPressureRank: Int,
        now: Date = Date()
    ) -> VerificationEvaluation {
        let elapsed = max(0, now.timeIntervalSince(session.startedAt))
        let remaining = max(0, Int((session.watchDurationSeconds - elapsed).rounded()))
        let cpuDelta = currentCPU - session.beforeCPUPercent
        let memDelta = currentMemoryPercent - session.beforeMemoryPercent
        let pressureImproved = currentPressureRank < session.beforePressureRank
        let isComplete = elapsed >= session.watchDurationSeconds

        if !isComplete && elapsed < 15 {
            return VerificationEvaluation(
                outcome: .watching,
                remainingSeconds: remaining,
                cpuDeltaPoints: cpuDelta,
                memoryDeltaPoints: memDelta,
                pressureImproved: pressureImproved,
                summary: "Observing \(session.targetAppName) after \(session.actionLabel) — waiting for macOS to settle (\(remaining)s left).",
                isComplete: false
            )
        }

        if pressureImproved || cpuDelta <= -12 || memDelta <= -5 {
            return VerificationEvaluation(
                outcome: .improved,
                remainingSeconds: remaining,
                cpuDeltaPoints: cpuDelta,
                memoryDeltaPoints: memDelta,
                pressureImproved: pressureImproved,
                summary: String(
                    format: "Improved after closing %@: CPU %+.0f pts • Memory %+.0f pts%@.",
                    session.targetAppName,
                    cpuDelta,
                    memDelta,
                    pressureImproved ? " • Pressure dropped" : ""
                ),
                isComplete: isComplete
            )
        }

        if cpuDelta <= -5 || memDelta <= -2 {
            return VerificationEvaluation(
                outcome: .slightlyImproved,
                remainingSeconds: remaining,
                cpuDeltaPoints: cpuDelta,
                memoryDeltaPoints: memDelta,
                pressureImproved: pressureImproved,
                summary: String(
                    format: "Slight improvement so far: CPU %+.0f pts • Memory %+.0f pts.",
                    cpuDelta,
                    memDelta
                ),
                isComplete: isComplete
            )
        }

        return VerificationEvaluation(
            outcome: isComplete ? .noChange : .watching,
            remainingSeconds: remaining,
            cpuDeltaPoints: cpuDelta,
            memoryDeltaPoints: memDelta,
            pressureImproved: pressureImproved,
            summary: isComplete
                ? String(
                    format: "No clear drop after closing %@ (CPU %+.0f pts • Memory %+.0f pts). Another app or macOS task may be the real cause.",
                    session.targetAppName,
                    cpuDelta,
                    memDelta
                )
                : String(
                    format: "Still checking (%ds left): CPU %+.0f pts • Memory %+.0f pts.",
                    remaining,
                    cpuDelta,
                    memDelta
                ),
            isComplete: isComplete
        )
    }
}
