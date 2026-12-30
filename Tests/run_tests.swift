import Foundation

// Zero-dependency regression tests for ClearTask's core reliability math.
// Run via: bash Tests/run_tests.sh

@main
struct ClearTaskTests {
    static var passed = 0
    static var failed = 0

    static func expectEqual(_ label: String, _ actual: Bool, _ expected: Bool) {
        if actual == expected {
            passed += 1
            print("  ✓ \(label)")
        } else {
            failed += 1
            print("  ✗ \(label) — expected \(expected), got \(actual)")
        }
    }

    static func expectApprox(_ label: String, _ actual: Double, _ expected: Double, tolerance: Double = 0.01) {
        if abs(actual - expected) <= tolerance {
            passed += 1
            print("  ✓ \(label)")
        } else {
            failed += 1
            print("  ✗ \(label) — expected ~\(expected), got \(actual)")
        }
    }

    static func main() {
        print("Running ClearTask v2.7.0 (Build 17) Full Regression Tests...")

// 1. Normal multi-core process delta (1.5 full cores over 2.0 seconds)
do {
    let id = ProcessIdentity(pid: 500, startTimeSec: 1_700_000_000, startTimeUSec: 123)
    let prev = ProcessDeltaState(
        identity: id,
        cpuTotalNs: 10_000_000_000,
        diskReadBytes: 1_000_000,
        diskWriteBytes: 2_000_000,
        wakeups: 100,
        monotonicTimestamp: 100.0
    )
    let res = TelemetryMath.computeProcessDelta(
        previous: prev,
        currentIdentity: id,
        currentCPUTotalNs: 13_000_000_000, // +3s CPU over 2s wall = 150%
        currentDiskReadBytes: 1_400_000,
        currentDiskWriteBytes: 2_600_000,
        currentWakeups: 150,
        nowMonotonic: 102.0
    )
    expectApprox("Multi-core CPU delta (150%)", res.cpuPercent, 150.0)
    expectApprox("Disk read rate (200 KB/s)", res.diskReadBytesPerSec, 200_000.0)
    expectApprox("Disk write rate (300 KB/s)", res.diskWriteBytesPerSec, 300_000.0)
    expectApprox("Wakeups per second (25/s)", res.wakeupsPerSec, 25.0)
    expectEqual("Not marked as PID reuse", res.wasResetForPIDReuse, false)
}

// 2. PID reuse safeguard (same PID, new start time => MUST reset to 0)
do {
    let oldID = ProcessIdentity(pid: 777, startTimeSec: 1_700_000_100, startTimeUSec: 0)
    let newID = ProcessIdentity(pid: 777, startTimeSec: 1_700_000_500, startTimeUSec: 0)
    let prev = ProcessDeltaState(
        identity: oldID,
        cpuTotalNs: 5_000_000_000,
        diskReadBytes: 10_000,
        diskWriteBytes: 20_000,
        wakeups: 50,
        monotonicTimestamp: 200.0
    )
    let res = TelemetryMath.computeProcessDelta(
        previous: prev,
        currentIdentity: newID,
        currentCPUTotalNs: 90_000_000_000, // Would spike massively if PID reuse wasn't caught!
        currentDiskReadBytes: 99_000_000,
        currentDiskWriteBytes: 88_000_000,
        currentWakeups: 5_000,
        nowMonotonic: 202.0
    )
    expectEqual("PID reuse detected", res.wasResetForPIDReuse, true)
    expectApprox("PID reuse resets CPU to 0", res.cpuPercent, 0.0)
    expectApprox("PID reuse resets disk read to 0", res.diskReadBytesPerSec, 0.0)
    expectApprox("PID reuse resets wakeups to 0", res.wakeupsPerSec, 0.0)
}

// 3. Counter reset / backwards counter safety
do {
    let id = ProcessIdentity(pid: 888, startTimeSec: 1_700_000_200, startTimeUSec: 42)
    let prev = ProcessDeltaState(
        identity: id,
        cpuTotalNs: 50_000_000_000,
        diskReadBytes: 10_000_000,
        diskWriteBytes: 10_000_000,
        wakeups: 1000,
        monotonicTimestamp: 300.0
    )
    let res = TelemetryMath.computeProcessDelta(
        previous: prev,
        currentIdentity: id,
        currentCPUTotalNs: 1_000_000, // Decreased
        currentDiskReadBytes: 500,    // Decreased
        currentDiskWriteBytes: 500,   // Decreased
        currentWakeups: 10,           // Decreased
        nowMonotonic: 302.0
    )
    expectApprox("Backwards CPU clamps safely to 0", res.cpuPercent, 0.0)
    expectApprox("Backwards disk read clamps safely to 0", res.diskReadBytesPerSec, 0.0)
    expectApprox("Backwards disk write clamps safely to 0", res.diskWriteBytesPerSec, 0.0)
    expectApprox("Backwards wakeups clamp safely to 0", res.wakeupsPerSec, 0.0)
}

// 4. Short sampling interval guard (dt <= 0.2s)
do {
    let id = ProcessIdentity(pid: 999, startTimeSec: 1_700_000_300, startTimeUSec: 1)
    let prev = ProcessDeltaState(
        identity: id,
        cpuTotalNs: 1_000_000_000,
        diskReadBytes: 0,
        diskWriteBytes: 0,
        wakeups: 0,
        monotonicTimestamp: 400.0
    )
    let res = TelemetryMath.computeProcessDelta(
        previous: prev,
        currentIdentity: id,
        currentCPUTotalNs: 2_000_000_000,
        currentDiskReadBytes: 10_000,
        currentDiskWriteBytes: 10_000,
        currentWakeups: 10,
        nowMonotonic: 400.05
    )
    expectApprox("Short dt <= 0.2s returns 0 CPU", res.cpuPercent, 0.0)
}

// 5. Per-interface network tracking (switch Wi-Fi/Ethernet + counter wrap)
do {
    let prev: [String: NetworkCounters] = [
        "en0": NetworkCounters(inBytes: 1_000, outBytes: 500),
        "en1": NetworkCounters(inBytes: 9_000_000, outBytes: 3_000_000) // Unplugged on next tick
    ]
    let curr: [String: NetworkCounters] = [
        "en0": NetworkCounters(inBytes: 3_000, outBytes: 1_500), // +2000 in, +1000 out over 2s
        "en2": NetworkCounters(inBytes: 50_000, outBytes: 25_000) // Newly plugged in (should NOT spike)
    ]
    let res = TelemetryMath.computeNetworkDelta(previous: prev, current: curr, dt: 2.0)
    expectEqual("Matched only continuing interface (en0)", res.matchedInterfaces == 1, true)
    expectApprox("Per-interface in rate (1000 B/s)", res.inBytesPerSec, 1_000.0)
    expectApprox("Per-interface out rate (500 B/s)", res.outBytesPerSec, 500.0)
    expectEqual("No phantom reset", res.skippedResetCount == 0, true)

    let wrappedCurr: [String: NetworkCounters] = [
        "en0": NetworkCounters(inBytes: 200, outBytes: 2_000) // in wrapped/reset
    ]
    let wrapRes = TelemetryMath.computeNetworkDelta(previous: prev, current: wrappedCurr, dt: 2.0)
    expectEqual("Detected 1 wrapped counter", wrapRes.skippedResetCount == 1, true)
    expectApprox("Wrapped inBytes clamps to 0", wrapRes.inBytesPerSec, 0.0)
    expectApprox("Unaffected outBytes still accurate (750 B/s)", wrapRes.outBytesPerSec, 750.0)
}

// 6. Freshness status transitions
do {
    let base = Date(timeIntervalSince1970: 1_000_000)
    expectEqual("Paused wins over live", TelemetryMath.evaluateFreshness(lastSampleDate: base, refreshInterval: 2, isPaused: true, isCalibrating: false, now: base) == .paused, true)
    expectEqual("Nil date => calibrating", TelemetryMath.evaluateFreshness(lastSampleDate: nil, refreshInterval: 2, isPaused: false, isCalibrating: false, now: base) == .calibrating, true)
    expectEqual("2s old => live", TelemetryMath.evaluateFreshness(lastSampleDate: base, refreshInterval: 2, isPaused: false, isCalibrating: false, now: base.addingTimeInterval(2)) == .live, true)
    expectEqual("8s old => aging", TelemetryMath.evaluateFreshness(lastSampleDate: base, refreshInterval: 2, isPaused: false, isCalibrating: false, now: base.addingTimeInterval(8)) == .aging, true)
    expectEqual("20s old => stale", TelemetryMath.evaluateFreshness(lastSampleDate: base, refreshInterval: 2, isPaused: false, isCalibrating: false, now: base.addingTimeInterval(20)) == .stale, true)
}

// 7. Memory pressure fallback
do {
    expectEqual("50% RAM => calm (0)", TelemetryMath.fallbackMemoryPressureRank(usedBytes: 50, totalBytes: 100) == 0, true)
    expectEqual("75% RAM => busy (1)", TelemetryMath.fallbackMemoryPressureRank(usedBytes: 75, totalBytes: 100) == 1, true)
    expectEqual("90% RAM => heavy (2)", TelemetryMath.fallbackMemoryPressureRank(usedBytes: 90, totalBytes: 100) == 2, true)
    expectEqual("Zero total safe", TelemetryMath.fallbackMemoryPressureRank(usedBytes: 10, totalBytes: 0) == 0, true)
}

// 8. Quiet Hours overnight wrap
do {
    expectEqual("Disabled always false", TelemetryMath.isInQuietHours(nowMinutes: 60, startMinutes: 1320, endMinutes: 420, enabled: false), false)
    expectEqual("Overnight 23:00 inside 22:00-07:00", TelemetryMath.isInQuietHours(nowMinutes: 23 * 60, startMinutes: 22 * 60, endMinutes: 7 * 60, enabled: true), true)
    expectEqual("Overnight 03:00 inside 22:00-07:00", TelemetryMath.isInQuietHours(nowMinutes: 3 * 60, startMinutes: 22 * 60, endMinutes: 7 * 60, enabled: true), true)
    expectEqual("Overnight 12:00 outside 22:00-07:00", TelemetryMath.isInQuietHours(nowMinutes: 12 * 60, startMinutes: 22 * 60, endMinutes: 7 * 60, enabled: true), false)
    expectEqual("Equal start/end disables quiet hours", TelemetryMath.isInQuietHours(nowMinutes: 12 * 60, startMinutes: 600, endMinutes: 600, enabled: true), false)
}

// 9. Health Score (weights sum to 100, calm vs heavy, delta explanation)
do {
    let calmReport = IntelligenceEngine.computeHealthScore(
        input: HealthScoreInput(
            isCalibrating: false,
            totalCPUPercent: 15,
            memoryPressureRank: 0,
            memoryUsedPercent: 55,
            swapUsedBytes: 0,
            diskFreeBytes: 120_000_000_000,
            thermalRank: 0,
            hasBattery: true,
            isOnACPower: true,
            batteryPercent: 95,
            uptimeSeconds: 2 * 86400,
            topAppName: "Safari",
            previousScore: 90
        )
    )
    let weightSum = calmReport.components.reduce(0) { $0 + $1.weightPercent }
    expectEqual("Health score weights sum to 100", weightSum == 100, true)
    expectEqual("Calm Mac scores >= 80", calmReport.overallScore >= 80, true)
    expectEqual("Calm verdict label", calmReport.verdictLabel == "Calm", true)

    let heavyReport = IntelligenceEngine.computeHealthScore(
        input: HealthScoreInput(
            isCalibrating: false,
            totalCPUPercent: 95,
            memoryPressureRank: 2,
            memoryUsedPercent: 96,
            swapUsedBytes: 6_000_000_000,
            diskFreeBytes: 5_000_000_000,
            thermalRank: 2,
            hasBattery: true,
            isOnACPower: false,
            batteryPercent: 8,
            uptimeSeconds: 30 * 86400,
            topAppName: "VideoRenderer",
            previousScore: calmReport.overallScore
        )
    )
    expectEqual("Heavy Mac scores < 55", heavyReport.overallScore < 55, true)
    expectEqual("Heavy verdict label", heavyReport.verdictLabel == "Heavy", true)
    expectEqual("Negative delta tracked", (heavyReport.deltaFromPrevious ?? 0) < 0, true)
}

// 10. Baseline comparison ("What's Changed?")
do {
    let now = Date()
    var points: [TimelinePoint] = []
    for i in 0..<4 {
        points.append(TimelinePoint(timestamp: now.addingTimeInterval(Double(i)), cpuUser: 10, cpuSystem: 5, cpuTotal: 15, memoryUsedPercent: 50, swapUsedMB: 0, diskReadKBps: 100, diskWriteKBps: 50, netInKBps: 10, netOutKBps: 5))
    }
    let tooFew = IntelligenceEngine.buildBaselineComparison(points: points, currentCPU: 80, currentMemoryPercent: 60, currentDiskKBps: 200, topAppName: "Chrome")
    expectEqual("Baseline waits for 8+ samples", tooFew.hasBaseline, false)

    for i in 4..<10 {
        points.append(TimelinePoint(timestamp: now.addingTimeInterval(Double(i)), cpuUser: 12, cpuSystem: 6, cpuTotal: 18, memoryUsedPercent: 52, swapUsedMB: 0, diskReadKBps: 100, diskWriteKBps: 50, netInKBps: 10, netOutKBps: 5))
    }
    let jumped = IntelligenceEngine.buildBaselineComparison(points: points, currentCPU: 75, currentMemoryPercent: 55, currentDiskKBps: 150, topAppName: "Chrome")
    expectEqual("Baseline active at 10 samples", jumped.hasBaseline, true)
    expectEqual("Detects big CPU jump", jumped.headline.contains("jumped"), true)
}

// 11. Per-app behavior profile (stable high RAM under green pressure is NOT unusual; sharp CPU spike IS)
do {
    let now = Date()
    var prof: AppBehaviorProfile? = nil
    for i in 0..<8 {
        prof = IntelligenceEngine.updateAppProfile(
            existing: prof,
            groupKey: "bundle:/Applications/Chrome.app",
            displayName: "Google Chrome",
            cpuPercent: 8.0,
            memoryBytes: 3_500_000_000,
            energyScore: 10,
            helperCount: 6,
            memoryPressureRank: 0,
            now: now.addingTimeInterval(Double(i * 2))
        )
    }
    expectEqual("Stable high RAM under green pressure is NOT unusual", prof?.isUnusualNow == false, true)

    let spiked = IntelligenceEngine.updateAppProfile(
        existing: prof,
        groupKey: "bundle:/Applications/Chrome.app",
        displayName: "Google Chrome",
        cpuPercent: 85.0,
        memoryBytes: 3_600_000_000,
        energyScore: 90,
        helperCount: 6,
        memoryPressureRank: 0,
        now: now.addingTimeInterval(20)
    )
    expectEqual("Sharp CPU spike vs history IS unusual", spiked.isUnusualNow, true)
}

// 12. Before-and-After Verification
do {
    let start = Date(timeIntervalSince1970: 5_000)
    let session = VerificationSnapshotData(
        targetAppName: "HeavyApp",
        actionLabel: "Quit Gently",
        startedAt: start,
        watchDurationSeconds: 90,
        beforeCPUPercent: 78,
        beforeMemoryPercent: 84,
        beforePressureRank: 2,
        beforeSwapBytes: 2_000_000_000
    )
    let improved = IntelligenceEngine.evaluateVerification(
        session: session,
        currentCPU: 22,
        currentMemoryPercent: 68,
        currentPressureRank: 0,
        now: start.addingTimeInterval(40)
    )
    expectEqual("Verification detects improvement", improved.outcome == .improved, true)

    let noChange = IntelligenceEngine.evaluateVerification(
        session: session,
        currentCPU: 77,
        currentMemoryPercent: 84,
        currentPressureRank: 2,
        now: start.addingTimeInterval(95)
    )
    expectEqual("Verification honestly reports no change", noChange.outcome == .noChange, true)
    expectEqual("Verification marks complete after 90s", noChange.isComplete, true)
}

// 13. Multi-range history buffer bounds
do {
    let buf = MultiRangeHistoryBuffer()
    let t0 = Date(timeIntervalSince1970: 10_000)
    for i in 0..<100 {
        buf.append(
            TimelinePoint(
                timestamp: t0.addingTimeInterval(Double(i * 2)),
                cpuUser: Double(i % 50),
                cpuSystem: 5,
                cpuTotal: Double(i % 50) + 5,
                memoryUsedPercent: 55,
                swapUsedMB: 100,
                diskReadKBps: 50,
                diskWriteKBps: 20,
                netInKBps: 10,
                netOutKBps: 5
            )
        )
    }
    expectEqual("live2m caps at 60 samples", buf.points(for: .live2m).count == 60, true)
    expectEqual("min15 buckets down cleanly", buf.points(for: .min15).count <= 90 && buf.points(for: .min15).count < 100, true)
    expectEqual("hour24 records into bucket", buf.points(for: .hour24).count >= 1, true)
}

// 14. Privacy redaction, HTML escaping & 6-step diagnostic report generation
do {
    let redacted = DiagnosticsEngine.redactText(
        "Path: /Users/alice/Downloads/secret.pdf owned by Alice",
        username: "alice",
        homeDirectory: "/Users/alice"
    )
    expectEqual("Home path redacted", redacted.contains("/Users/[redacted]"), true)
    expectEqual("Username redacted", !redacted.lowercased().contains("alice"), true)

    let shortUserSafe = DiagnosticsEngine.redactText("Hello al", username: "al", homeDirectory: "")
    expectEqual("Short <3-char username does not corrupt prose", shortUserSafe == "Hello al", true)

    let escaped = DiagnosticsEngine.escapeHTML("<script>&\"test\"</script>")
    expectEqual("HTML escapes script tag safely", !escaped.contains("<script>") && escaped.contains("&lt;script&gt;"), true)

    let steps = DiagnosticsEngine.runSixStepCheck(
        cpuPercent: 25,
        memoryPressureRank: 0,
        memoryUsedPercent: 55,
        swapUsedBytes: 0,
        diskFreeBytes: 100_000_000_000,
        diskTotalBytes: 500_000_000_000,
        diskBytesPerSec: 1_000_000,
        thermalRank: 0,
        thermalLabel: "Cool (Normal)",
        startupCount: 8,
        backgroundCount: 12,
        topAppName: "Safari",
        healthScore: 92,
        verdictLabel: "Calm"
    )
    expectEqual("6-step check emits exactly 6 steps", steps.count == 6, true)

    let model = DiagnosticReportModel(
        generatedAt: Date(timeIntervalSince1970: 1_700_000_000),
        appVersion: "1.3.0",
        buildNumber: 4,
        architecture: "Apple Silicon (arm64)",
        macOSVersion: "macOS 15.0",
        hardwareModel: "Mac14,2",
        healthScore: 92,
        verdictLabel: "Calm",
        cpuPercent: 25,
        memoryUsedPercent: 55,
        memoryPressureLabel: "Calm",
        swapText: "0 MB",
        diskFreeGB: 100,
        diskTotalGB: 500,
        thermalLabel: "Cool (Normal)",
        uptimeText: "2d 4h 0m",
        startupItemCount: 8,
        unreadableProcessCount: 3,
        selfOverheadText: "0.3% CPU, 38 MB, 2.5 ms/scan",
        batterySummary: "90% (AC), Healthy (96%), 42 cycles",
        steps: steps,
        topApps: [DiagnosticAppLine(name: "/Users/alice/App<1>", memoryText: "500 MB", cpuText: "3.2%", category: "Apps", isProtected: false)]
    )

    let txt = DiagnosticsEngine.renderTXT(model, redact: true, username: "alice", homeDirectory: "/Users/alice")
    expectEqual("TXT report includes redacted marker", txt.contains("[redacted]"), true)

    let jsonStr = DiagnosticsEngine.renderJSON(model, redact: true, username: "alice", homeDirectory: "/Users/alice")
    let jsonValid = (try? JSONSerialization.jsonObject(with: Data(jsonStr.utf8))) != nil
    expectEqual("JSON report parses validly", jsonValid, true)

    let html = DiagnosticsEngine.renderHTML(model, redact: true, username: "alice", homeDirectory: "/Users/alice")
    expectEqual("HTML report redacts & escapes app name", html.contains("[redacted]") && html.contains("&lt;1&gt;"), true)
}

// 15. DashboardLayout customization, bounds safety, last-card guard & persistence
do {
    let def = DashboardLayout.defaultLayout
    expectEqual("Default layout has 5 visible cards", def.visibleCardsInOrder.count == 5, true)

    let movedUpAtTop = def.moving(.processor, direction: -1)
    expectEqual("Moving top card up stays in bounds", movedUpAtTop.normalizedOrder().first == .processor, true)

    let swapped = def.moving(.memory, direction: -1)
    expectEqual("Moving memory up swaps with processor", swapped.normalizedOrder()[0] == .memory && swapped.normalizedOrder()[1] == .processor, true)

    var hiding = def
    hiding = hiding.togglingVisibility(.processor)
    hiding = hiding.togglingVisibility(.memory)
    hiding = hiding.togglingVisibility(.energy)
    hiding = hiding.togglingVisibility(.disk)
    hiding = hiding.togglingVisibility(.network) // Must be blocked so 1 card stays visible!
    expectEqual("Cannot hide last remaining metric card", hiding.visibleCardsInOrder.count == 1, true)

    let encoded = swapped.togglingVisibility(.energy).encode()
    let decoded = DashboardLayout.decode(from: encoded)
    expectEqual("Encode/decode preserves custom order", decoded.normalizedOrder()[0] == .memory, true)
    expectEqual("Encode/decode preserves hidden card", !decoded.isVisible(.energy), true)

    let recovered = DashboardLayout.decode(from: Data("not-json".utf8))
    expectEqual("Corrupt layout recovers to default", recovered == .defaultLayout, true)
}

// 16. InsightsEngine: Stress moments deduplication, Sleep drain math & Report Compare
do {
    let t0 = Date(timeIntervalSince1970: 20_000)
    var moments: [StressMoment] = []
    let healthy = StressMoment(timestamp: t0, score: 92, verdict: "Calm", cpuPercent: 10, memoryPressureLabel: "Calm", thermalLabel: "Cool", topAppName: nil, summary: "OK")
    moments = InsightsEngine.recordStressMoment(existing: moments, candidate: healthy)
    expectEqual("Calm score above threshold ignored", moments.isEmpty, true)

    let dip1 = StressMoment(timestamp: t0, score: 65, verdict: "Busy", cpuPercent: 60, memoryPressureLabel: "Busy", thermalLabel: "Warm", topAppName: "Zoom", summary: "Busy")
    let dip2Worse = StressMoment(timestamp: t0.addingTimeInterval(20), score: 48, verdict: "Heavy", cpuPercent: 88, memoryPressureLabel: "Heavy", thermalLabel: "Hot", topAppName: "Zoom", summary: "Heavy")
    moments = InsightsEngine.recordStressMoment(existing: moments, candidate: dip1)
    moments = InsightsEngine.recordStressMoment(existing: moments, candidate: dip2Worse)
    expectEqual("Nearby dips within 60s coalesce to worse reading", moments.count == 1 && moments[0].score == 48, true)

    let shortSleep = InsightsEngine.evaluateSleepDrain(sleptAt: t0, wokeAt: t0.addingTimeInterval(30), startPercent: 90, wakePercent: 89, wasPluggedInAtSleep: false)
    expectEqual("Short <1m sleep ignored", shortSleep == nil, true)

    let overnight = InsightsEngine.evaluateSleepDrain(sleptAt: t0, wokeAt: t0.addingTimeInterval(8 * 3600), startPercent: 80, wakePercent: 62, wasPluggedInAtSleep: false)
    expectEqual("Overnight 18% drop measured", overnight?.dropPercent == 18, true)
    expectEqual("High hourly drain explained", overnight?.explanation.contains("Noticeable") == true, true)

    let jsonA = """
    {"generatedAt":"2026-12-26T10:00:00Z","app":{"version":"2.0.0","build":5},"health":{"score":62,"verdict":"Busy","cpuPercent":72.0,"memoryUsedPercent":84.0,"memoryPressure":"Busy","diskFreeGB":25.0,"thermalState":"Warm (Fair)"}}
    """
    let jsonB = """
    {"generatedAt":"2026-12-27T10:00:00Z","app":{"version":"2.1.0","build":6},"health":{"score":88,"verdict":"Calm","cpuPercent":18.0,"memoryUsedPercent":58.0,"memoryPressure":"Calm","diskFreeGB":42.0,"thermalState":"Cool (Normal)"}}
    """
    let parsedA = InsightsEngine.parseReportJSON(data: Data(jsonA.utf8))
    let parsedB = InsightsEngine.parseReportJSON(data: Data(jsonB.utf8))
    expectEqual("Valid JSON reports parse cleanly", parsedA != nil && parsedB != nil, true)
    expectEqual("Invalid JSON returns nil safely", InsightsEngine.parseReportJSON(data: Data("nope".utf8)) == nil, true)

    if let a = parsedA, let b = parsedB {
        let diff = InsightsEngine.compareReports(earlier: a, later: b)
        expectEqual("Report diff detects +26 improvement", diff.scoreDelta == 26 && diff.overallTrend == "Improved", true)
    }
}

// 17. TrendPersistence: 7-day pruning, cap, roundtrip & corrupt recovery
do {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let old = PersistedTrendPoint(timestamp: now.addingTimeInterval(-9 * 86400), cpuUser: 10, cpuSystem: 5, cpuTotal: 15, memoryUsedPercent: 50, swapUsedMB: 0, diskReadKBps: 10, diskWriteKBps: 10, netInKBps: 5, netOutKBps: 2)
    let fresh = PersistedTrendPoint(timestamp: now.addingTimeInterval(-3600), cpuUser: 20, cpuSystem: 8, cpuTotal: 28, memoryUsedPercent: 60, swapUsedMB: 120, diskReadKBps: 20, diskWriteKBps: 15, netInKBps: 8, netOutKBps: 3)

    let pruned = TrendPersistence.prune([old, fresh], now: now)
    expectEqual("Prunes points older than 7 days", pruned.count == 1 && pruned[0] == fresh, true)

    let encoded = TrendPersistence.encode([old, fresh], now: now)
    let decoded = TrendPersistence.decode(from: encoded, now: now)
    expectEqual("Trend encode/decode roundtrip preserves fresh point", decoded.count == 1 && decoded[0].cpuTotal == 28, true)

    let corrupt = TrendPersistence.decode(from: Data("broken".utf8), now: now)
    expectEqual("Corrupt trend JSON returns empty safely", corrupt.isEmpty, true)

    var many: [PersistedTrendPoint] = []
    for i in 0..<1100 {
        many.append(PersistedTrendPoint(timestamp: now.addingTimeInterval(-Double(1100 - i) * 60), cpuUser: 5, cpuSystem: 2, cpuTotal: 7, memoryUsedPercent: 45, swapUsedMB: 0, diskReadKBps: 0, diskWriteKBps: 0, netInKBps: 0, netOutKBps: 0))
    }
    let capped = TrendPersistence.prune(many, now: now)
    expectEqual("Trend storage caps at 1008 entries", capped.count == 1008, true)
}

// 18. ProcessSafety: live TOCTOU PID-reuse revalidation & audit log cap
do {
    let target = TerminationTarget(pid: 4242, expectedStartSec: 1_700_000_000, expectedStartUSec: 55, expectedRawName: "TextEdit", displayName: "TextEdit", isProtected: false, isForce: true)

    let valid = ProcessSafety.validateBeforeTermination(target: target, liveStartSec: 1_700_000_000, liveStartUSec: 55, liveRawName: "TextEdit")
    expectEqual("Matching PID, start time, and name allowed", valid == .safeToProceed, true)

    let reused = ProcessSafety.validateBeforeTermination(target: target, liveStartSec: 1_700_000_999, liveStartUSec: 0, liveRawName: "TextEdit")
    if case .blockedPIDReused = reused { expectEqual("Reused PID blocked safely", true, true) } else { expectEqual("Reused PID blocked safely", false, true) }

    let mismatch = ProcessSafety.validateBeforeTermination(target: target, liveStartSec: 1_700_000_000, liveStartUSec: 55, liveRawName: "OtherApp")
    if case .blockedNameMismatch = mismatch { expectEqual("Renamed/mismatched process blocked safely", true, true) } else { expectEqual("Renamed/mismatched process blocked safely", false, true) }

    let gone = ProcessSafety.validateBeforeTermination(target: target, liveStartSec: nil, liveStartUSec: nil, liveRawName: nil)
    if case .blockedProcessGone = gone { expectEqual("Already-closed process skipped safely", true, true) } else { expectEqual("Already-closed process skipped safely", false, true) }

    let protTarget = TerminationTarget(pid: 1, expectedStartSec: 100, expectedStartUSec: 0, expectedRawName: "launchd", displayName: "launchd", isProtected: true, isForce: true)
    let protCheck = ProcessSafety.validateBeforeTermination(target: protTarget, liveStartSec: 100, liveStartUSec: 0, liveRawName: "launchd")
    if case .blockedProtected = protCheck { expectEqual("Protected system process blocked", true, true) } else { expectEqual("Protected system process blocked", false, true) }

    var log: [ActionAuditEntry] = []
    for i in 0..<60 {
        log = ProcessSafety.appendAudit(
            existing: log,
            entry: ActionAuditEntry(timestamp: Date(), actionLabel: "Quit Gently", targetName: "App\(i)", pid: Int32(100 + i), resultLabel: "Sent", detail: "ok")
        )
    }
    expectEqual("Action audit log caps at 50 entries", log.count == 50, true)
    expectEqual("Action audit log keeps newest entry first", log.first?.targetName == "App59", true)
}

// 19. HealthScore data-confidence & missing-data renormalization safeguards
do {
    let missingStorage = IntelligenceEngine.computeHealthScore(
        input: HealthScoreInput(
            isCalibrating: false,
            totalCPUPercent: 10,
            memoryPressureRank: 0,
            memoryUsedPercent: 45,
            swapUsedBytes: 0,
            diskFreeBytes: 0,
            thermalRank: 0,
            hasBattery: false,
            isOnACPower: true,
            batteryPercent: 100,
            uptimeSeconds: 86400,
            topAppName: "Finder",
            previousScore: nil,
            diskDataAvailable: false,
            unreadableProcessCount: 0
        )
    )
    expectEqual("Missing storage excluded from components", !missingStorage.components.contains { $0.id == "storage" }, true)
    expectEqual("Missing storage lowers confidence to Medium", missingStorage.dataConfidence == "Medium", true)

    let restrictedMany = IntelligenceEngine.computeHealthScore(
        input: HealthScoreInput(
            isCalibrating: false,
            totalCPUPercent: 15,
            memoryPressureRank: 0,
            memoryUsedPercent: 50,
            swapUsedBytes: 0,
            diskFreeBytes: 100_000_000_000,
            thermalRank: 0,
            hasBattery: false,
            isOnACPower: true,
            batteryPercent: 100,
            uptimeSeconds: 30 * 86400,
            topAppName: nil,
            previousScore: nil,
            diskDataAvailable: true,
            unreadableProcessCount: 40
        )
    )
    expectEqual("Restricted processes lower confidence to Medium", restrictedMany.dataConfidence == "Medium", true)
    expectEqual("Healthy 30d uptime stays Calm (>= 85)", restrictedMany.overallScore >= 85, true)

    let lowConfidence = IntelligenceEngine.computeHealthScore(
        input: HealthScoreInput(
            isCalibrating: false,
            totalCPUPercent: 15,
            memoryPressureRank: 0,
            memoryUsedPercent: 50,
            swapUsedBytes: 0,
            diskFreeBytes: 0,
            thermalRank: 0,
            hasBattery: false,
            isOnACPower: true,
            batteryPercent: 100,
            uptimeSeconds: 86400,
            topAppName: nil,
            previousScore: nil,
            diskDataAvailable: false,
            unreadableProcessCount: 50
        )
    )
    expectEqual("Missing storage + restricted lowers confidence to Low", lowConfidence.dataConfidence == "Low", true)
}

// 20. Release 2.3.0: Correlation-aware root causes & richer app profiles
do {
    let now = Date(timeIntervalSince1970: 1_900_000_000)
    var prof: AppBehaviorProfile? = nil
    for i in 0..<8 {
        prof = IntelligenceEngine.updateAppProfile(
            existing: prof,
            groupKey: "bundle:/Applications/Safari.app",
            displayName: "Safari",
            cpuPercent: 5.0,
            memoryBytes: 800_000_000,
            energyScore: 6.0,
            helperCount: 4,
            memoryPressureRank: 0,
            now: now.addingTimeInterval(Double(i * 2)),
            diskBytesPerSec: 100_000,
            wakeupsPerSec: 12.0,
            runtimeSeconds: 3600
        )
    }
    expectApprox("Profile tracks average wake-ups", prof?.averageWakeupsPerSec ?? 0, 12.0, tolerance: 0.5)
    expectEqual("Profile records runtime since launch", (prof?.runtimeSeconds ?? 0) >= 3600, true)

    let grewCalm = IntelligenceEngine.updateAppProfile(
        existing: prof,
        groupKey: "bundle:/Applications/Safari.app",
        displayName: "Safari",
        cpuPercent: 6.0,
        memoryBytes: 1_500_000_000, // +700 MB vs baseline, yet Green pressure
        energyScore: 8.0,
        helperCount: 5,
        memoryPressureRank: 0,
        now: now.addingTimeInterval(20),
        diskBytesPerSec: 25_000_000,
        wakeupsPerSec: 18.0,
        runtimeSeconds: 3620
    )
    expectEqual("Memory growth under green pressure NOT flagged unusual", !grewCalm.isUnusualNow, true)
    expectEqual("Calm baseline notice populated under green pressure", grewCalm.calmNotice?.contains("Green") == true, true)
    expectApprox("Peak disk tracks spike (25 MB/s)", grewCalm.peakDiskBytesPerSec, 25_000_000.0)

    let multi = IntelligenceEngine.correlateSignals(
        appName: "Exporter",
        cpuPercent: 85,
        diskBytesPerSec: 40_000_000,
        memoryPressureRank: 1,
        thermalRank: 1,
        sustainedHighCPUSamples: 10,
        profileSampleCount: 15,
        unreadableProcessCount: 5
    )
    expectEqual("Correlated multi-signal sustained strain => High confidence", multi.confidence == "High", true)
    expectEqual("Collects 4 matched signals", multi.signals.count == 4, true)

    let limited = IntelligenceEngine.correlateSignals(
        appName: "Exporter",
        cpuPercent: 85,
        diskBytesPerSec: 40_000_000,
        memoryPressureRank: 1,
        thermalRank: 1,
        sustainedHighCPUSamples: 10,
        profileSampleCount: 2,
        unreadableProcessCount: 5
    )
    expectEqual("Short profile window (<4 samples) => Low confidence", limited.confidence == "Low", true)
}

// 21. Release 2.4.0: StorageInsights (largest files, old downloads, duplicate grouping)
do {
    let now = Date(timeIntervalSince1970: 1_900_000_000)
    let f1 = ScannedFileItem(name: "movie.mp4", path: "/Users/test/Movies/movie.mp4", sizeBytes: 500_000_000, modifiedDate: now.addingTimeInterval(-5 * 86400), folderGroup: "Movies")
    let f2 = ScannedFileItem(name: "installer_copy1.dmg", path: "/Users/test/Downloads/installer_copy1.dmg", sizeBytes: 100_000_000, modifiedDate: now.addingTimeInterval(-100 * 86400), folderGroup: "Downloads")
    let f3 = ScannedFileItem(name: "installer_copy2.dmg", path: "/Users/test/Desktop/installer_copy2.dmg", sizeBytes: 100_000_000, modifiedDate: now.addingTimeInterval(-10 * 86400), folderGroup: "Desktop")
    let f4 = ScannedFileItem(name: "recent.pdf", path: "/Users/test/Downloads/recent.pdf", sizeBytes: 2_000_000, modifiedDate: now.addingTimeInterval(-5 * 86400), folderGroup: "Downloads")

    let largest = StorageInsights.topLargestFiles([f4, f2, f1, f3], limit: 2)
    expectEqual("Top largest returns 2 sorted descending", largest.count == 2 && largest[0].name == "movie.mp4", true)

    let oldDL = StorageInsights.findOldDownloads([f1, f2, f3, f4], now: now, minAgeDays: 30)
    expectEqual("Finds only old Downloads (100d => 90+ days)", oldDL.count == 1 && oldDL[0].ageBucket == "90+ days", true)

    let sizeCandidates = StorageInsights.candidateDuplicateSizes([f1, f2, f3, f4])
    expectEqual("Pre-groups only matching 100 MB files", sizeCandidates.count == 1 && sizeCandidates[100_000_000]?.count == 2, true)

    let dups = StorageInsights.groupDuplicatesByHash([
        (path: f2.path, sizeBytes: f2.sizeBytes, sha256: "abc123"),
        (path: f3.path, sizeBytes: f3.sizeBytes, sha256: "abc123"),
        (path: f1.path, sizeBytes: f1.sizeBytes, sha256: "unique999")
    ])
    expectEqual("Groups verified duplicate hash into 1 group", dups.count == 1, true)
    expectEqual("Computes wasted bytes = 1 copy (100 MB)", dups.first?.wastedBytes == 100_000_000, true)
}

// 22. Release 2.5.0: ThemeMath (hex parsing, formatting, WCAG contrast, CustomPaletteConfig)
do {
    let black = ThemeMath.parseHex("#000000")
    let white = ThemeMath.parseHex("FFFFFF")
    expectEqual("Parses #000000 and FFFFFF validly", black != nil && white != nil, true)
    expectEqual("Rejects malformed hex string", ThemeMath.parseHex("#12ZZ99") == nil, true)
    expectEqual("Formats hex uppercase", ThemeMath.formatHex(RGBColor(r: 0.0, g: 1.0, b: 0.0)) == "#00FF00", true)
    if let b = black, let w = white {
        expectEqual("White on black passes readability (>= 4.5)", ThemeMath.isReadableContrast(w, on: b), true)
        expectEqual("Nearly identical grays fail readability", !ThemeMath.isReadableContrast(RGBColor(r: 0.5, g: 0.5, b: 0.5), on: RGBColor(r: 0.52, g: 0.52, b: 0.52)), true)
    }
    let cfg = CustomPaletteConfig(backgroundHex: "#000000", primaryTextHex: "#FFFFFF", accentHex: "#0D9488")
    let roundtrip = CustomPaletteConfig.decode(from: cfg.encode())
    expectEqual("CustomPaletteConfig encodes/decodes cleanly", roundtrip == cfg, true)
}

// 23. Release 2.6.0: Auto-Slow refresh interval & SavedPalettePreset helpers
do {
    expectApprox("Auto-Slow slows hidden window to 5s (alerts OFF)", TelemetryMath.effectiveRefreshInterval(baseInterval: 2.0, autoSlowEnabled: true, alertsEnabled: false, windowVisible: false, lowBattery: false), 5.0)
    expectApprox("Auto-Slow slows low battery to 5s (alerts OFF)", TelemetryMath.effectiveRefreshInterval(baseInterval: 2.0, autoSlowEnabled: true, alertsEnabled: false, windowVisible: true, lowBattery: true), 5.0)
    expectApprox("High-Usage Alerts override Auto-Slow", TelemetryMath.effectiveRefreshInterval(baseInterval: 2.0, autoSlowEnabled: true, alertsEnabled: true, windowVisible: false, lowBattery: true), 2.0)
    expectApprox("Disabled Auto-Slow keeps base interval", TelemetryMath.effectiveRefreshInterval(baseInterval: 2.0, autoSlowEnabled: false, alertsEnabled: false, windowVisible: false, lowBattery: true), 2.0)

    let p1 = SavedPalettePreset(name: "Night Study", config: CustomPaletteConfig(backgroundHex: "#000000", accentHex: "#0D9488"))
    let p1Updated = SavedPalettePreset(name: "night study", config: CustomPaletteConfig(backgroundHex: "#010101", accentHex: "#7C3AED"))
    var list = ThemeMath.upsertPreset(p1, into: [])
    list = ThemeMath.upsertPreset(p1Updated, into: list)
    expectEqual("Upsert replaces preset case-insensitively", list.count == 1 && list.first?.config.accentHex == "#7C3AED", true)

    let exported = ThemeMath.encodeSinglePreset(p1Updated)
    let imported = ThemeMath.decodeSinglePreset(from: exported)
    expectEqual("Single preset JSON roundtrips cleanly & rejects bad JSON", imported == p1Updated && ThemeMath.decodeSinglePreset(from: Data("bad".utf8)) == nil, true)
}

// 24. Release 2.6.1: Palette filename sanitization & split storage completeness labels
do {
    expectEqual("Sanitizes slashes, colons, backslashes & spaces", ThemeMath.safeFilenameComponent("Day/Night: A\\B") == "Day_Night_A_B", true)
    expectEqual("Strips leading/trailing dots safely", ThemeMath.safeFilenameComponent("..Night..") == "Night", true)
    expectEqual("Falls back when preset name has only invalid chars", ThemeMath.safeFilenameComponent("///:::") == "Custom", true)
    expectEqual("Truncates overly long preset filenames to 48 chars", ThemeMath.safeFilenameComponent(String(repeating: "a", count: 60)).count == 48, true)

    expectEqual("Complete scan label when neither cap hit", StorageInsights.scanCompletenessLabel(wasFolderCapped: false, wasDuplicateHashCapped: false, duplicateFilesHashed: 12).hasPrefix("Complete"), true)
    expectEqual("Folder-only cap label mentions 25,000-file cap", StorageInsights.scanCompletenessLabel(wasFolderCapped: true, wasDuplicateHashCapped: false, duplicateFilesHashed: 12).contains("25,000-file"), true)
    expectEqual("Hash-only cap label mentions SHA-256 cap", StorageInsights.scanCompletenessLabel(wasFolderCapped: false, wasDuplicateHashCapped: true, duplicateFilesHashed: 60).contains("60-file SHA-256"), true)
    expectEqual("Combined cap label mentions both caps", StorageInsights.scanCompletenessLabel(wasFolderCapped: true, wasDuplicateHashCapped: true, duplicateFilesHashed: 60).contains("folder & 60-file SHA-256"), true)
}

// 25. Release 2.7.0: Live Power (W), legacy DashboardLayout migration & Multi-Network VPN separation
do {
    // 25a. PowerTelemetryData mW -> W + TimeRemaining=65535 sentinel ignored
    let acTelemetry = TelemetryMath.computeLivePower(
        voltageMilliVolts: 12_308,
        amperageMilliAmps: 0,
        telemetrySystemLoadMW: 43_899,
        telemetrySystemPowerInMW: 43_899,
        telemetryBatteryPowerMW: 0,
        adapterRatedWatts: 90,
        timeRemainingMinutes: 65_535,
        isExternalConnected: true,
        isCharging: false
    )
    expectApprox("Telemetry SystemLoad converts mW to 43.9 W", acTelemetry.systemLoadWatts ?? 0, 43.899, tolerance: 0.01)
    expectEqual("Adapter rated watts captured (90 W)", acTelemetry.adapterRatedWatts == 90, true)
    expectEqual("TimeRemaining 65535 sentinel ignored as nil", acTelemetry.timeRemainingMinutes == nil, true)
    expectEqual("Primary watts prefers SystemLoad on AC", acTelemetry.sourceLabel == "System Load (Measured)", true)

    // 25b. Battery fallback: signed negative discharge (Voltage * mA)
    let discharging = TelemetryMath.computeLivePower(
        voltageMilliVolts: 12_000,
        amperageMilliAmps: -1_500,
        telemetrySystemLoadMW: nil,
        telemetrySystemPowerInMW: nil,
        telemetryBatteryPowerMW: nil,
        adapterRatedWatts: nil,
        timeRemainingMinutes: 245,
        isExternalConnected: false,
        isCharging: false
    )
    expectApprox("Negative amperage gives -18.0 W battery flow", discharging.batteryWatts ?? 0, -18.0, tolerance: 0.01)
    expectApprox("Primary watts shows abs 18.0 W discharging", discharging.primaryWatts ?? 0, 18.0, tolerance: 0.01)
    expectEqual("Valid time remaining preserved (245 min)", discharging.timeRemainingMinutes == 245, true)

    // 25c. DashboardLayout legacy "diskNet" JSON migrates cleanly into [.disk, .network]
    let legacyJSON = """
    {"cardOrder":["processor","memory","energy","diskNet"],"hiddenCards":["diskNet"],"showSecondaryStrip":true,"showLiveChart":true,"showTopApps":true}
    """.data(using: .utf8)
    let migrated = DashboardLayout.decode(from: legacyJSON)
    expectEqual("Legacy diskNet expands to disk + network in order", migrated.cardOrder == [.processor, .memory, .energy, .disk, .network], true)
    expectEqual("Legacy hidden diskNet hides both disk + network", migrated.hiddenCards.contains(.disk) && migrated.hiddenCards.contains(.network), true)

    // 25d. Multi-network deltas exclude VPN (utun*) from physical total while reporting it separately
    let prevNet: [String: NetworkCounters] = [
        "en0": NetworkCounters(inBytes: 1_000, outBytes: 200),
        "en7": NetworkCounters(inBytes: 500, outBytes: 100),
        "utun3": NetworkCounters(inBytes: 1_000, outBytes: 200)
    ]
    let currNet: [String: NetworkCounters] = [
        "en0": NetworkCounters(inBytes: 3_000, outBytes: 600),
        "en7": NetworkCounters(inBytes: 1_500, outBytes: 300),
        "utun3": NetworkCounters(inBytes: 3_000, outBytes: 600)
    ]
    let multiNet = TelemetryMath.computeNetworkInterfaceDeltas(previous: prevNet, current: currNet, dt: 2.0)
    expectApprox("Physical total excludes VPN (1500 B/s down)", multiNet.total.inBytesPerSec, 1_500.0)
    expectEqual("Reports all 3 interfaces separately", multiNet.interfaces.count == 3, true)
    expectEqual("utun3 flagged as virtual VPN", multiNet.interfaces.first(where: { $0.name == "utun3" })?.isVirtualVPN == true, true)
    expectEqual("Physical en0 sorted ahead of VPN utun3", multiNet.interfaces.first?.name == "en0", true)
}

        print("")
        print("Results: \(passed) passed, \(failed) failed")
        exit(failed == 0 ? 0 : 1)
    }
}
