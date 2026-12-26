import Foundation

struct StorageFolderSummary: Identifiable {
    let id: String
    let displayName: String
    let path: String
    let sizeBytes: UInt64
    let isPartial: Bool
    let isCaution: Bool
    let plainExplanation: String
    let safetyLabel: String
}

enum StorageAnalyzer {
    private struct TargetSpec {
        let name: String
        let relativePath: String
        let isCaution: Bool
        let safetyLabel: String
        let explanation: String
    }

    private static let targets: [TargetSpec] = [
        TargetSpec(
            name: "Downloads",
            relativePath: "Downloads",
            isCaution: false,
            safetyLabel: "Safe to Review",
            explanation: "Old installers (.dmg/.pkg), zip files, and videos often pile up here."
        ),
        TargetSpec(
            name: "Desktop",
            relativePath: "Desktop",
            isCaution: false,
            safetyLabel: "Safe to Review",
            explanation: "Screenshots, recordings, and temporary files saved on your Desktop."
        ),
        TargetSpec(
            name: "Movies",
            relativePath: "Movies",
            isCaution: false,
            safetyLabel: "Safe to Review",
            explanation: "Large screen recordings, exports, and video libraries."
        ),
        TargetSpec(
            name: "Pictures",
            relativePath: "Pictures",
            isCaution: true,
            safetyLabel: "Personal Media",
            explanation: "Your Photos library and personal images — manage through the Photos app."
        ),
        TargetSpec(
            name: "Documents",
            relativePath: "Documents",
            isCaution: true,
            safetyLabel: "Personal Files",
            explanation: "Work and personal documents — review carefully inside Finder."
        ),
        TargetSpec(
            name: "App Caches",
            relativePath: "Library/Caches",
            isCaution: true,
            safetyLabel: "Review Inside Apps",
            explanation: "Temporary browser and app caches. macOS rebuilds them, though closing apps first is safer."
        ),
        TargetSpec(
            name: "App Logs",
            relativePath: "Library/Logs",
            isCaution: false,
            safetyLabel: "Safe to Review",
            explanation: "Diagnostic text logs written by apps over time."
        ),
        TargetSpec(
            name: "App Support Data",
            relativePath: "Library/Application Support",
            isCaution: true,
            safetyLabel: "Caution: Live App Data",
            explanation: "Stores active app settings, profiles, and databases — never delete blindly."
        ),
        TargetSpec(
            name: "Trash",
            relativePath: ".Trash",
            isCaution: false,
            safetyLabel: "Deleted Items Waiting",
            explanation: "Files moved to Trash still use disk space until you empty Trash in Finder."
        )
    ]

    /// Strictly on-demand, read-only folder sizing inside the user's own home directory.
    /// Never prompts for Full Disk Access and never deletes or modifies any files.
    static func scanUserFolders(maxFilesPerFolder: Int = 25_000) -> [StorageFolderSummary] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        var results: [StorageFolderSummary] = []

        for spec in targets {
            let folderURL = home.appendingPathComponent(spec.relativePath)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: folderURL.path, isDirectory: &isDir), isDir.boolValue else {
                continue
            }

            let sized = directorySize(url: folderURL, maxItems: maxFilesPerFolder)
            results.append(
                StorageFolderSummary(
                    id: folderURL.path,
                    displayName: spec.name,
                    path: folderURL.path,
                    sizeBytes: sized.bytes,
                    isPartial: sized.wasCapped,
                    isCaution: spec.isCaution,
                    plainExplanation: spec.explanation,
                    safetyLabel: spec.safetyLabel
                )
            )
        }

        return results.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private static func directorySize(url: URL, maxItems: Int) -> (bytes: UInt64, wasCapped: Bool) {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileSizeKey]
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [.skipsPackageDescendants],
            errorHandler: { _, _ in true } // Skip unreadable items cleanly without throwing
        ) else {
            return (0, true)
        }

        var total: UInt64 = 0
        var count = 0
        var capped = false

        for case let fileURL as URL in enumerator {
            count += 1
            if count > maxItems {
                capped = true
                break
            }
            if let values = try? fileURL.resourceValues(forKeys: Set(keys)),
               values.isRegularFile == true {
                let allocated = values.totalFileAllocatedSize ?? values.fileSize ?? 0
                if allocated > 0 {
                    total &+= UInt64(allocated)
                }
            }
        }
        return (total, capped)
    }
}
