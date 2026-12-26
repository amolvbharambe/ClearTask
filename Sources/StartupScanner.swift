import Foundation

enum StartupScanner {
    static func scanAll() -> [StartupItem] {
        let fm = FileManager.default
        let userAgents = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents").path
        let allAgents = "/Library/LaunchAgents"
        let daemons = "/Library/LaunchDaemons"

        var items: [StartupItem] = []
        items.append(contentsOf: scanDirectory(userAgents, scope: .user))
        items.append(contentsOf: scanDirectory(allAgents, scope: .allUsers))
        items.append(contentsOf: scanDirectory(daemons, scope: .systemDaemon))

        return items.sorted {
            if $0.scope != $1.scope {
                return scopeOrder($0.scope) < scopeOrder($1.scope)
            }
            return $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }

    private static func scopeOrder(_ scope: StartupItem.Scope) -> Int {
        switch scope {
        case .user: return 0
        case .allUsers: return 1
        case .systemDaemon: return 2
        }
    }

    private static func scanDirectory(_ directoryPath: String, scope: StartupItem.Scope) -> [StartupItem] {
        let fm = FileManager.default
        guard let filenames = try? fm.contentsOfDirectory(atPath: directoryPath) else {
            return []
        }

        var result: [StartupItem] = []
        for file in filenames where file.hasSuffix(".plist") {
            let fullPath = (directoryPath as NSString).appendingPathComponent(file)
            guard let data = fm.contents(atPath: fullPath),
                  let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
                continue
            }

            let label = (dict["Label"] as? String) ?? file.replacingOccurrences(of: ".plist", with: "")
            let runAtLoad = (dict["RunAtLoad"] as? Bool) ?? false
            let keepAlive: Bool
            if let kaBool = dict["KeepAlive"] as? Bool {
                keepAlive = kaBool
            } else if dict["KeepAlive"] is [String: Any] {
                keepAlive = true
            } else {
                keepAlive = false
            }
            let disabledFlag = (dict["Disabled"] as? Bool) ?? false

            let programSummary: String
            if let program = dict["Program"] as? String, !program.isEmpty {
                programSummary = program
            } else if let args = dict["ProgramArguments"] as? [String], let first = args.first {
                programSummary = first
            } else {
                programSummary = "(No program path listed)"
            }

            let displayName = cleanDisplayName(from: label, fallbackFile: file)
            let explanation = ProcessCatalog.startupExplanation(label: label, program: programSummary)

            result.append(
                StartupItem(
                    id: fullPath,
                    label: label,
                    displayName: displayName,
                    path: fullPath,
                    scope: scope,
                    runAtLoad: runAtLoad,
                    keepAlive: keepAlive,
                    isDisabledFlag: disabledFlag,
                    programSummary: programSummary,
                    plainExplanation: explanation
                )
            )
        }
        return result
    }

    private static func cleanDisplayName(from label: String, fallbackFile: String) -> String {
        let parts = label.split(separator: ".").map(String.init)
        if parts.count >= 3, ["com", "org", "net", "io", "ai", "app"].contains(parts[0].lowercased()) {
            return parts.dropFirst().joined(separator: " ")
                .replacingOccurrences(of: "-", with: " ")
                .replacingOccurrences(of: "_", with: " ")
                .capitalized
        }
        if !label.isEmpty { return label }
        return fallbackFile.replacingOccurrences(of: ".plist", with: "")
    }
}
