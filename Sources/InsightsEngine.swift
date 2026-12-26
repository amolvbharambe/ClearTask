import Foundation

struct StressMoment: Identifiable, Equatable {
    let id = UUID()
    let timestamp: Date
    let score: Int
    let verdict: String
    let cpuPercent: Double
    let memoryPressureLabel: String
    let thermalLabel: String
    let topAppName: String?
    let summary: String

    static func == (lhs: StressMoment, rhs: StressMoment) -> Bool {
        lhs.timestamp == rhs.timestamp && lhs.score == rhs.score && lhs.topAppName == rhs.topAppName
    }
}

struct SleepDrainEvent: Identifiable {
    let id = UUID()
    let sleptAt: Date
    let wokeAt: Date
    let durationSeconds: TimeInterval
    let startPercent: Int
    let wakePercent: Int
    let dropPercent: Int
    let wasPluggedInAtSleep: Bool
    let explanation: String
}

struct ParsedReportSummary: Equatable {
    let generatedAt: String
    let versionLabel: String
    let healthScore: Int
    let verdict: String
    let cpuPercent: Double
    let memoryUsedPercent: Double
    let memoryPressure: String
    let diskFreeGB: Double
    let thermalState: String
}

struct ReportDiffResult {
    let earlier: ParsedReportSummary
    let later: ParsedReportSummary
    let scoreDelta: Int
    let cpuDelta: Double
    let memoryDelta: Double
    let diskFreeDeltaGB: Double
    let headline: String
    let overallTrend: String // "Improved", "Similar", "Worse"
}

enum InsightsEngine {
    /// Tracks up to `maxCount` worst health-score dips during the session,
    /// coalescing moments that occur within `minSpacingSeconds` so one long call
    /// does not flood the entire list.
    static func recordStressMoment(
        existing: [StressMoment],
        candidate: StressMoment,
        thresholdScore: Int = 78,
        minSpacingSeconds: TimeInterval = 60,
        maxCount: Int = 5
    ) -> [StressMoment] {
        guard candidate.score <= thresholdScore else { return existing }
        var updated = existing

        if let nearbyIdx = updated.firstIndex(where: { abs($0.timestamp.timeIntervalSince(candidate.timestamp)) < minSpacingSeconds }) {
            // Keep the worse (lower-scoring) reading in that 60s window
            if candidate.score < updated[nearbyIdx].score {
                updated[nearbyIdx] = candidate
            }
        } else {
            updated.append(candidate)
        }

        // Sort worst score first, tie-break most recent
        updated.sort {
            if $0.score != $1.score { return $0.score < $1.score }
            return $0.timestamp > $1.timestamp
        }
        if updated.count > maxCount {
            updated = Array(updated.prefix(maxCount))
        }
        return updated
    }

    static func evaluateSleepDrain(
        sleptAt: Date,
        wokeAt: Date,
        startPercent: Int,
        wakePercent: Int,
        wasPluggedInAtSleep: Bool
    ) -> SleepDrainEvent? {
        let duration = wokeAt.timeIntervalSince(sleptAt)
        guard duration >= 60 else { return nil } // Ignore <1 min accidental lid taps
        let drop = max(0, startPercent - wakePercent)

        let explanation: String
        if wasPluggedInAtSleep {
            explanation = "Mac slept while plugged into wall power."
        } else if drop == 0 {
            explanation = "Zero measurable battery drop during sleep — great standby efficiency."
        } else if drop <= 3 {
            explanation = "Normal standby drain (\(drop)%) during sleep."
        } else {
            let hours = duration / 3600.0
            let ratePerHr = hours > 0 ? Double(drop) / hours : Double(drop)
            if ratePerHr >= 2.0 {
                explanation = String(
                    format: "Noticeable sleep drain (%.1f%%/hr). Common causes: Power Nap, Bluetooth wake-ups, external hubs, or apps preventing full sleep.",
                    ratePerHr
                )
            } else {
                explanation = "Mild battery drop during sleep (\(drop)%). Normal for longer standby windows."
            }
        }

        return SleepDrainEvent(
            sleptAt: sleptAt,
            wokeAt: wokeAt,
            durationSeconds: duration,
            startPercent: startPercent,
            wakePercent: wakePercent,
            dropPercent: drop,
            wasPluggedInAtSleep: wasPluggedInAtSleep,
            explanation: explanation
        )
    }

    static func parseReportJSON(data: Data) -> ParsedReportSummary? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let health = obj["health"] as? [String: Any] else {
            return nil
        }

        let app = obj["app"] as? [String: Any]
        let ver = (app?["version"] as? String) ?? "?"
        let build = (app?["build"] as? Int) ?? 0
        let gen = (obj["generatedAt"] as? String) ?? "Unknown time"

        let score = (health["score"] as? Int) ?? Int((health["score"] as? Double) ?? 0)
        let verdict = (health["verdict"] as? String) ?? "Unknown"
        let cpu = (health["cpuPercent"] as? Double) ?? Double((health["cpuPercent"] as? Int) ?? 0)
        let mem = (health["memoryUsedPercent"] as? Double) ?? Double((health["memoryUsedPercent"] as? Int) ?? 0)
        let pressure = (health["memoryPressure"] as? String) ?? "Unknown"
        let diskFree = (health["diskFreeGB"] as? Double) ?? Double((health["diskFreeGB"] as? Int) ?? 0)
        let thermal = (health["thermalState"] as? String) ?? "Unknown"

        return ParsedReportSummary(
            generatedAt: gen,
            versionLabel: build > 0 ? "v\(ver) (Build \(build))" : "v\(ver)",
            healthScore: max(0, min(100, score)),
            verdict: verdict,
            cpuPercent: cpu,
            memoryUsedPercent: mem,
            memoryPressure: pressure,
            diskFreeGB: diskFree,
            thermalState: thermal
        )
    }

    static func compareReports(earlier: ParsedReportSummary, later: ParsedReportSummary) -> ReportDiffResult {
        let scoreDelta = later.healthScore - earlier.healthScore
        let cpuDelta = later.cpuPercent - earlier.cpuPercent
        let memDelta = later.memoryUsedPercent - earlier.memoryUsedPercent
        let diskDelta = later.diskFreeGB - earlier.diskFreeGB

        let trend: String
        let headline: String
        if scoreDelta >= 5 {
            trend = "Improved"
            headline = "Health Score improved by +\(scoreDelta) pts (\(earlier.healthScore) → \(later.healthScore))"
        } else if scoreDelta <= -5 {
            trend = "Worse"
            headline = "Health Score dropped \(scoreDelta) pts (\(earlier.healthScore) → \(later.healthScore))"
        } else {
            trend = "Similar"
            headline = "Overall Health Score stayed similar (\(earlier.healthScore) → \(later.healthScore))"
        }

        return ReportDiffResult(
            earlier: earlier,
            later: later,
            scoreDelta: scoreDelta,
            cpuDelta: cpuDelta,
            memoryDelta: memDelta,
            diskFreeDeltaGB: diskDelta,
            headline: headline,
            overallTrend: trend
        )
    }
}
