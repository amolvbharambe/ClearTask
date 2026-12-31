import Foundation

struct DiagnosticAppLine {
    let name: String
    let memoryText: String
    let cpuText: String
    let category: String
    let isProtected: Bool
}

struct DiagnosticCheckStep: Identifiable {
    let id: Int
    let title: String
    let statusRank: Int // 0 calm, 1 busy, 2 heavy
    let summary: String
    let evidence: String
    let advice: String
}

struct DiagnosticReportModel {
    let generatedAt: Date
    let appVersion: String
    let buildNumber: Int
    let architecture: String
    let macOSVersion: String
    let hardwareModel: String
    let healthScore: Int
    let verdictLabel: String
    let cpuPercent: Double
    let memoryUsedPercent: Double
    let memoryPressureLabel: String
    let swapText: String
    let diskFreeGB: Double
    let diskTotalGB: Double
    let thermalLabel: String
    let uptimeText: String
    let startupItemCount: Int
    let unreadableProcessCount: Int
    let selfOverheadText: String
    let batterySummary: String
    let livePowerSummary: String
    let mountedDisksSummary: String
    let networkInterfacesSummary: String
    let steps: [DiagnosticCheckStep]
    let topApps: [DiagnosticAppLine]

    init(
        generatedAt: Date,
        appVersion: String,
        buildNumber: Int,
        architecture: String,
        macOSVersion: String,
        hardwareModel: String,
        healthScore: Int,
        verdictLabel: String,
        cpuPercent: Double,
        memoryUsedPercent: Double,
        memoryPressureLabel: String,
        swapText: String,
        diskFreeGB: Double,
        diskTotalGB: Double,
        thermalLabel: String,
        uptimeText: String,
        startupItemCount: Int,
        unreadableProcessCount: Int,
        selfOverheadText: String,
        batterySummary: String,
        livePowerSummary: String = "",
        mountedDisksSummary: String = "",
        networkInterfacesSummary: String = "",
        steps: [DiagnosticCheckStep],
        topApps: [DiagnosticAppLine]
    ) {
        self.generatedAt = generatedAt
        self.appVersion = appVersion
        self.buildNumber = buildNumber
        self.architecture = architecture
        self.macOSVersion = macOSVersion
        self.hardwareModel = hardwareModel
        self.healthScore = healthScore
        self.verdictLabel = verdictLabel
        self.cpuPercent = cpuPercent
        self.memoryUsedPercent = memoryUsedPercent
        self.memoryPressureLabel = memoryPressureLabel
        self.swapText = swapText
        self.diskFreeGB = diskFreeGB
        self.diskTotalGB = diskTotalGB
        self.thermalLabel = thermalLabel
        self.uptimeText = uptimeText
        self.startupItemCount = startupItemCount
        self.unreadableProcessCount = unreadableProcessCount
        self.selfOverheadText = selfOverheadText
        self.batterySummary = batterySummary
        self.livePowerSummary = livePowerSummary
        self.mountedDisksSummary = mountedDisksSummary
        self.networkInterfacesSummary = networkInterfacesSummary
        self.steps = steps
        self.topApps = topApps
    }
}

enum ReportExportFormat: String, CaseIterable, Identifiable {
    case html = "HTML (Readable)"
    case txt = "TXT (Plain Text)"
    case json = "JSON (Structured)"

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .html: return "html"
        case .txt: return "txt"
        case .json: return "json"
        }
    }
}

enum DiagnosticsEngine {
    static func redactText(_ input: String, username: String, homeDirectory: String) -> String {
        var result = input
        if !homeDirectory.isEmpty {
            result = result.replacingOccurrences(of: homeDirectory, with: "/Users/[redacted]", options: [.caseInsensitive])
        }
        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedUser.count >= 3 {
            result = result.replacingOccurrences(of: trimmedUser, with: "[user]", options: [.caseInsensitive])
        }
        return result
    }

    static func escapeHTML(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    static func runSixStepCheck(
        cpuPercent: Double,
        memoryPressureRank: Int,
        memoryUsedPercent: Double,
        swapUsedBytes: UInt64,
        diskFreeBytes: UInt64,
        diskTotalBytes: UInt64,
        diskBytesPerSec: Double,
        thermalRank: Int,
        thermalLabel: String,
        startupCount: Int,
        backgroundCount: Int,
        topAppName: String?,
        healthScore: Int,
        verdictLabel: String
    ) -> [DiagnosticCheckStep] {
        let cpuRank = cpuPercent >= 80 ? 2 : (cpuPercent >= 55 ? 1 : 0)
        let freeGB = Double(diskFreeBytes) / 1_000_000_000.0
        let totalGB = Double(diskTotalBytes) / 1_000_000_000.0
        let swapGB = Double(swapUsedBytes) / 1_073_741_824.0
        let diskMBps = diskBytesPerSec / 1_048_576.0
        let diskRank = freeGB < 10 ? 2 : (freeGB < 20 || diskMBps > 120 ? 1 : 0)
        let bgRank = startupCount > 25 ? 1 : 0
        let overallRank = healthScore < 55 ? 2 : (healthScore < 80 ? 1 : 0)

        let pressureText = memoryPressureRank == 2 ? "Red (High)" : (memoryPressureRank == 1 ? "Yellow (Tight)" : "Green (Healthy)")
        let topAppHint = topAppName.map { " Top app: \($0)." } ?? ""

        return [
            DiagnosticCheckStep(
                id: 1,
                title: "1. Checking Processor",
                statusRank: cpuRank,
                summary: cpuRank == 0 ? "Processor has plenty of breathing room." : (cpuRank == 1 ? "Processor is working moderately hard." : "Processor is heavily loaded right now."),
                evidence: String(format: "Total CPU: %.1f%%%@", cpuPercent, topAppHint),
                advice: cpuRank == 0 ? "No CPU action needed." : "Check Apps & Tasks sorted by CPU before deciding whether to wait or gently quit."
            ),
            DiagnosticCheckStep(
                id: 2,
                title: "2. Checking Memory & Swap",
                statusRank: memoryPressureRank,
                summary: memoryPressureRank == 0 ? "Memory Pressure is healthy." : (memoryPressureRank == 1 ? "Memory is getting tight." : "Memory is under heavy pressure."),
                evidence: String(format: "Pressure: %@ • %.0f%% used • Swap: %.2f GB", pressureText, memoryUsedPercent, swapGB),
                advice: memoryPressureRank == 0 ? "High RAM with Green pressure is healthy on macOS." : "Close unused browser tabs or gently quit large inactive apps."
            ),
            DiagnosticCheckStep(
                id: 3,
                title: "3. Checking Storage Capacity & Speed",
                statusRank: diskRank,
                summary: freeGB < 10 ? "Very low free storage detected." : (freeGB < 20 ? "Free storage is getting snug." : "Healthy free storage available."),
                evidence: String(format: "%.1f GB free of %.1f GB • Live disk I/O: %.1f MB/s", freeGB, totalGB, diskMBps),
                advice: freeGB < 20 ? "Review Storage Intelligence to spot large Downloads or caches (keep 15–20 GB free)." : "No storage cleanup needed right now."
            ),
            DiagnosticCheckStep(
                id: 4,
                title: "4. Checking Thermal State",
                statusRank: thermalRank,
                summary: thermalRank == 0 ? "Mac temperature state is normal." : (thermalRank == 1 ? "Mac is feeling warm." : "Mac is hot — macOS may slow itself briefly."),
                evidence: "macOS thermalState: \(thermalLabel) (public API; no invented °C reading)",
                advice: thermalRank == 0 ? "Airflow and cooling look good." : "Place Mac on a hard desk, keep vents clear, and pause heavy exports."
            ),
            DiagnosticCheckStep(
                id: 5,
                title: "5. Checking Background & Startup Activity",
                statusRank: bgRank,
                summary: startupCount > 25 ? "Quite a few startup helpers are registered." : "Startup helper count looks typical.",
                evidence: "\(startupCount) LaunchAgent/Daemon .plist file(s) • \(backgroundCount) background process(es)",
                advice: startupCount > 25 ? "Open Startup Items to review helpers and disable unneeded ones in System Settings." : "Background setup looks clean."
            ),
            DiagnosticCheckStep(
                id: 6,
                title: "6. Generating Final Verdict",
                statusRank: overallRank,
                summary: "Overall Mac Health: \(verdictLabel) (\(healthScore)/100).",
                evidence: "Combines Processor (30%), Memory (30%), Storage (15%), Thermal (15%), Power/Uptime (10%).",
                advice: overallRank == 0 ? "Everything looks healthy — export a report anytime for your records." : "Focus on the Amber/Red steps above first; quit apps gently before ever using Force Quit."
            )
        ]
    }

    static func renderTXT(
        _ model: DiagnosticReportModel,
        redact: Bool,
        username: String,
        homeDirectory: String
    ) -> String {
        let iso = ISO8601DateFormatter()
        var lines: [String] = []
        lines.append("========================================================")
        lines.append("ClearTask Diagnostic Report — \(model.appVersion) (Build \(model.buildNumber))")
        lines.append("========================================================")
        lines.append("Generated:       \(iso.string(from: model.generatedAt))")
        lines.append("Privacy Mode:    \(redact ? "Redacted (username/home path masked)" : "Unredacted")")
        lines.append("Architecture:    \(model.architecture)")
        lines.append("macOS Version:   \(model.macOSVersion)")
        lines.append("Hardware Model:  \(model.hardwareModel)")
        lines.append("Uptime:          \(model.uptimeText)")
        lines.append("Health Score:    \(model.healthScore)/100 (\(model.verdictLabel))")
        lines.append("Processor Power: \(String(format: "%.1f%%", model.cpuPercent))")
        lines.append("Active Memory:   \(String(format: "%.0f%%", model.memoryUsedPercent)) (Pressure: \(model.memoryPressureLabel), Swap: \(model.swapText))")
        lines.append("Free Storage:    \(String(format: "%.1f GB free / %.1f GB total", model.diskFreeGB, model.diskTotalGB))")
        lines.append("Thermal State:   \(model.thermalLabel)")
        lines.append("Battery Summary: \(model.batterySummary)")
        if !model.livePowerSummary.isEmpty {
            lines.append("Live Power:      \(model.livePowerSummary)")
        }
        if !model.mountedDisksSummary.isEmpty {
            lines.append("Mounted Disks:   \(model.mountedDisksSummary)")
        }
        if !model.networkInterfacesSummary.isEmpty {
            lines.append("Networks:        \(model.networkInterfacesSummary)")
        }
        lines.append("Self-Overhead:   \(model.selfOverheadText)")
        lines.append("Restricted Procs:\(model.unreadableProcessCount > 0 ? " \(model.unreadableProcessCount) root/SIP processes limited by macOS" : " 0")")
        lines.append("")
        lines.append("--- 6-Step Mac Performance Check ---")
        for step in model.steps {
            let tag = step.statusRank == 2 ? "HEAVY" : (step.statusRank == 1 ? "BUSY" : "CALM")
            lines.append("[\(tag)] \(step.title): \(step.summary)")
            lines.append("   Evidence: \(step.evidence)")
            lines.append("   Advice:   \(step.advice)")
        }
        lines.append("")
        lines.append("--- Top Running Items ---")
        for app in model.topApps {
            lines.append("• \(app.name) [\(app.category)\(app.isProtected ? ", Protected" : "")] — Memory: \(app.memoryText) | CPU: \(app.cpuText)")
        }

        let raw = lines.joined(separator: "\n")
        return redact ? redactText(raw, username: username, homeDirectory: homeDirectory) : raw
    }

    static func renderJSON(
        _ model: DiagnosticReportModel,
        redact: Bool,
        username: String,
        homeDirectory: String
    ) -> String {
        let iso = ISO8601DateFormatter()
        let dict: [String: Any] = [
            "reportVersion": 1,
            "generatedAt": iso.string(from: model.generatedAt),
            "privacyRedacted": redact,
            "app": [
                "name": "ClearTask",
                "version": model.appVersion,
                "build": model.buildNumber,
                "architecture": model.architecture,
                "selfOverhead": model.selfOverheadText
            ],
            "system": [
                "macOS": model.macOSVersion,
                "hardwareModel": model.hardwareModel,
                "uptime": model.uptimeText,
                "battery": model.batterySummary,
                "livePower": model.livePowerSummary,
                "mountedDisks": model.mountedDisksSummary,
                "networkInterfaces": model.networkInterfacesSummary,
                "startupItemCount": model.startupItemCount,
                "restrictedProcessCount": model.unreadableProcessCount
            ],
            "health": [
                "score": model.healthScore,
                "verdict": model.verdictLabel,
                "cpuPercent": model.cpuPercent,
                "memoryUsedPercent": model.memoryUsedPercent,
                "memoryPressure": model.memoryPressureLabel,
                "swap": model.swapText,
                "diskFreeGB": model.diskFreeGB,
                "diskTotalGB": model.diskTotalGB,
                "thermalState": model.thermalLabel
            ],
            "steps": model.steps.map { step in
                [
                    "id": step.id,
                    "title": step.title,
                    "status": step.statusRank == 2 ? "heavy" : (step.statusRank == 1 ? "busy" : "calm"),
                    "summary": step.summary,
                    "evidence": step.evidence,
                    "advice": step.advice
                ]
            },
            "topApps": model.topApps.map { app in
                [
                    "name": app.name,
                    "category": app.category,
                    "memory": app.memoryText,
                    "cpu": app.cpuText,
                    "protected": app.isProtected
                ]
            }
        ]

        let raw: String
        if let data = try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys]),
           let str = String(data: data, encoding: .utf8) {
            raw = str
        } else {
            raw = "{\"error\":\"Could not serialize report\"}"
        }
        return redact ? redactText(raw, username: username, homeDirectory: homeDirectory) : raw
    }

    static func renderHTML(
        _ model: DiagnosticReportModel,
        redact: Bool,
        username: String,
        homeDirectory: String
    ) -> String {
        let iso = ISO8601DateFormatter()
        let maybeRedact: (String) -> String = { text in
            redact ? redactText(text, username: username, homeDirectory: homeDirectory) : text
        }
        let esc: (String) -> String = { text in
            escapeHTML(maybeRedact(text))
        }

        let badgeColor = model.healthScore >= 80 ? "#1f9d55" : (model.healthScore >= 55 ? "#d97706" : "#dc2626")

        let stepRows = model.steps.map { step -> String in
            let color = step.statusRank == 2 ? "#dc2626" : (step.statusRank == 1 ? "#d97706" : "#1f9d55")
            let label = step.statusRank == 2 ? "Heavy" : (step.statusRank == 1 ? "Busy" : "Calm")
            return """
            <tr>
              <td><strong>\(esc(step.title))</strong></td>
              <td><span style="color:\(color);font-weight:600;">\(label)</span></td>
              <td>\(esc(step.summary))<br><small style="color:#666;">\(esc(step.evidence))</small></td>
              <td>\(esc(step.advice))</td>
            </tr>
            """
        }.joined(separator: "\n")

        let appRows = model.topApps.map { app -> String in
            """
            <tr>
              <td>\(esc(app.name))</td>
              <td>\(esc(app.category))\(app.isProtected ? " (Protected)" : "")</td>
              <td>\(esc(app.memoryText))</td>
              <td>\(esc(app.cpuText))</td>
            </tr>
            """
        }.joined(separator: "\n")

        return """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>ClearTask Diagnostic Report</title>
        <style>
          body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; margin: 28px; color: #18181b; background: #f8fafc; line-height: 1.45; }
          .card { background: #ffffff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 18px; margin-bottom: 16px; }
          .score { display: inline-block; font-size: 28px; font-weight: 700; color: \(badgeColor); }
          table { width: 100%; border-collapse: collapse; margin-top: 8px; }
          th, td { border-bottom: 1px solid #e2e8f0; padding: 9px 10px; text-align: left; vertical-align: top; font-size: 13px; }
          th { background: #f1f5f9; font-size: 12px; text-transform: uppercase; color: #475569; }
          small { color: #64748b; }
        </style>
        </head>
        <body>
          <div class="card">
            <h1 style="margin:0 0 4px 0;">ClearTask Diagnostic Report</h1>
            <small>\(esc("v\(model.appVersion) (Build \(model.buildNumber)) • \(model.architecture) • Generated \(iso.string(from: model.generatedAt)) • \(redact ? "Privacy Redacted" : "Unredacted")"))</small>
            <div style="margin-top:12px;">
              <span class="score">\(model.healthScore)/100</span>
              <span style="font-size:16px;font-weight:600;color:\(badgeColor);margin-left:8px;">\(esc(model.verdictLabel))</span>
            </div>
            <p style="margin:8px 0 0 0;font-size:13px;">
              \(esc(model.macOSVersion)) • \(esc(model.hardwareModel)) • Uptime: \(esc(model.uptimeText))<br>
              CPU: \(String(format: "%.1f%%", model.cpuPercent)) • Memory: \(String(format: "%.0f%%", model.memoryUsedPercent)) (\(esc(model.memoryPressureLabel)), Swap \(esc(model.swapText))) • Storage Free: \(String(format: "%.1f GB / %.1f GB", model.diskFreeGB, model.diskTotalGB))<br>
              Thermal State: \(esc(model.thermalLabel)) • Battery: \(esc(model.batterySummary)) • Self-Overhead: \(esc(model.selfOverheadText))\(model.livePowerSummary.isEmpty ? "" : "<br>Live Power: \(esc(model.livePowerSummary))")\(model.mountedDisksSummary.isEmpty ? "" : "<br>Mounted Disks: \(esc(model.mountedDisksSummary))")\(model.networkInterfacesSummary.isEmpty ? "" : "<br>Networks: \(esc(model.networkInterfacesSummary))")
            </p>
          </div>
          <div class="card">
            <h2 style="margin:0 0 6px 0;font-size:16px;">6-Step Mac Performance Check</h2>
            <table>
              <thead><tr><th>Step</th><th>Status</th><th>Finding & Evidence</th><th>Advice</th></tr></thead>
              <tbody>\(stepRows)</tbody>
            </table>
          </div>
          <div class="card">
            <h2 style="margin:0 0 6px 0;font-size:16px;">Top Running Items</h2>
            <table>
              <thead><tr><th>App</th><th>Category</th><th>Active Memory</th><th>CPU</th></tr></thead>
              <tbody>\(appRows)</tbody>
            </table>
          </div>
          <small>Generated 100% offline by ClearTask. No data was transmitted over any network.</small>
        </body>
        </html>
        """
    }
}
