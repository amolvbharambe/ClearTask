import CryptoKit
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

struct StorageDeepReport {
    let scannedAt: Date
    let folders: [StorageFolderSummary]
    let largestFiles: [ScannedFileItem]
    let oldDownloads: [OldDownloadItem]
    let duplicateGroups: [DuplicateGroup]
    let filesVisited: Int
    let duplicateFilesHashed: Int
    let wasFolderCapped: Bool
    let wasDuplicateHashCapped: Bool

    var wasPartiallyCapped: Bool {
        wasFolderCapped || wasDuplicateHashCapped
    }
}

enum StorageAnalyzer {
    private struct TargetSpec {
        let name: String
        let relativePath: String
        let isCaution: Bool
        let safetyLabel: String
        let explanation: String
        let inspectForDuplicates: Bool
    }

    private static let targets: [TargetSpec] = [
        TargetSpec(
            name: "Downloads",
            relativePath: "Downloads",
            isCaution: false,
            safetyLabel: "Safe to Review",
            explanation: "Old installers (.dmg/.pkg), zip files, and videos often pile up here.",
            inspectForDuplicates: true
        ),
        TargetSpec(
            name: "Desktop",
            relativePath: "Desktop",
            isCaution: false,
            safetyLabel: "Safe to Review",
            explanation: "Screenshots, recordings, and temporary files saved on your Desktop.",
            inspectForDuplicates: true
        ),
        TargetSpec(
            name: "Movies",
            relativePath: "Movies",
            isCaution: false,
            safetyLabel: "Safe to Review",
            explanation: "Large screen recordings, exports, and video libraries.",
            inspectForDuplicates: true
        ),
        TargetSpec(
            name: "Pictures",
            relativePath: "Pictures",
            isCaution: true,
            safetyLabel: "Personal Media",
            explanation: "Your Photos library and personal images — manage through the Photos app.",
            inspectForDuplicates: false
        ),
        TargetSpec(
            name: "Documents",
            relativePath: "Documents",
            isCaution: true,
            safetyLabel: "Personal Files",
            explanation: "Work and personal documents — review carefully inside Finder.",
            inspectForDuplicates: true
        ),
        TargetSpec(
            name: "App Caches",
            relativePath: "Library/Caches",
            isCaution: true,
            safetyLabel: "Review Inside Apps",
            explanation: "Temporary browser and app caches. macOS rebuilds them, though closing apps first is safer.",
            inspectForDuplicates: false
        ),
        TargetSpec(
            name: "App Logs",
            relativePath: "Library/Logs",
            isCaution: false,
            safetyLabel: "Safe to Review",
            explanation: "Diagnostic text logs written by apps over time.",
            inspectForDuplicates: false
        ),
        TargetSpec(
            name: "App Support Data",
            relativePath: "Library/Application Support",
            isCaution: true,
            safetyLabel: "Caution: Live App Data",
            explanation: "Stores active app settings, profiles, and databases — never delete blindly.",
            inspectForDuplicates: false
        ),
        TargetSpec(
            name: "Trash",
            relativePath: ".Trash",
            isCaution: false,
            safetyLabel: "Deleted Items Waiting",
            explanation: "Files moved to Trash still use disk space until you empty Trash in Finder.",
            inspectForDuplicates: false
        )
    ]

    /// Strictly on-demand, read-only folder sizing + drill-down insights inside `~`.
    /// Never prompts for Full Disk Access and never deletes or modifies any files.
    static func scanUserFoldersDeep(
        maxFilesPerFolder: Int = 25_000,
        maxDuplicateFilesHashed: Int = 60
    ) -> StorageDeepReport {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let now = Date()

        var folders: [StorageFolderSummary] = []
        var allFiles: [ScannedFileItem] = []
        var dupPool: [ScannedFileItem] = []
        var totalVisited = 0
        var folderCapped = false
        var dupHashCapped = false

        for spec in targets {
            let folderURL = home.appendingPathComponent(spec.relativePath)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: folderURL.path, isDirectory: &isDir), isDir.boolValue else {
                continue
            }

            let scanned = scanDirectory(
                url: folderURL,
                groupName: spec.name,
                maxItems: maxFilesPerFolder,
                keepFileRecords: !spec.isCaution || spec.inspectForDuplicates
            )
            totalVisited += scanned.visitedCount
            if scanned.wasCapped { folderCapped = true }

            folders.append(
                StorageFolderSummary(
                    id: folderURL.path,
                    displayName: spec.name,
                    path: folderURL.path,
                    sizeBytes: scanned.bytes,
                    isPartial: scanned.wasCapped,
                    isCaution: spec.isCaution,
                    plainExplanation: spec.explanation,
                    safetyLabel: spec.safetyLabel
                )
            )

            allFiles.append(contentsOf: scanned.largeFiles)
            if spec.inspectForDuplicates {
                dupPool.append(contentsOf: scanned.largeFiles)
            }
        }

        let largest = StorageInsights.topLargestFiles(allFiles, limit: 15)
        let oldDownloads = StorageInsights.findOldDownloads(allFiles, now: now, minAgeDays: 30)

        // Pre-filter by exact byte size (1 MB – 250 MB) before streaming SHA-256
        let candidates = StorageInsights.candidateDuplicateSizes(dupPool)
        var hashed: [(path: String, sizeBytes: UInt64, sha256: String)] = []
        var hashedCount = 0

        for (size, group) in candidates.sorted(by: { $0.key > $1.key }) {
            for item in group {
                if hashedCount >= maxDuplicateFilesHashed {
                    dupHashCapped = true
                    break
                }
                hashedCount += 1
                if let digest = sha256Stream(path: item.path) {
                    hashed.append((path: item.path, sizeBytes: size, sha256: digest))
                }
            }
            if hashedCount >= maxDuplicateFilesHashed { break }
        }

        let dupGroups = StorageInsights.groupDuplicatesByHash(hashed)

        return StorageDeepReport(
            scannedAt: now,
            folders: folders.sorted { $0.sizeBytes > $1.sizeBytes },
            largestFiles: largest,
            oldDownloads: Array(oldDownloads.prefix(20)),
            duplicateGroups: Array(dupGroups.prefix(15)),
            filesVisited: totalVisited,
            duplicateFilesHashed: hashedCount,
            wasFolderCapped: folderCapped,
            wasDuplicateHashCapped: dupHashCapped
        )
    }

    /// Backwards-compatible folder-only scan wrapper.
    static func scanUserFolders(maxFilesPerFolder: Int = 25_000) -> [StorageFolderSummary] {
        scanUserFoldersDeep(maxFilesPerFolder: maxFilesPerFolder).folders
    }

    private static func scanDirectory(
        url: URL,
        groupName: String,
        maxItems: Int,
        keepFileRecords: Bool
    ) -> (bytes: UInt64, wasCapped: Bool, visitedCount: Int, largeFiles: [ScannedFileItem]) {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .isRegularFileKey,
            .totalFileAllocatedSizeKey,
            .fileSizeKey,
            .contentModificationDateKey
        ]
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [.skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else {
            return (0, true, 0, [])
        }

        var total: UInt64 = 0
        var count = 0
        var capped = false
        var records: [ScannedFileItem] = []

        for case let fileURL as URL in enumerator {
            count += 1
            if count > maxItems {
                capped = true
                break
            }
            if let values = try? fileURL.resourceValues(forKeys: Set(keys)),
               values.isRegularFile == true {
                let logical = UInt64(max(0, values.fileSize ?? 0))
                let allocated = values.totalFileAllocatedSize.map { UInt64(max(0, $0)) } ?? logical
                total &+= allocated

                if keepFileRecords && (logical >= 1_048_576 || groupName == "Downloads") {
                    records.append(
                        ScannedFileItem(
                            name: fileURL.lastPathComponent,
                            path: fileURL.path,
                            sizeBytes: logical > 0 ? logical : allocated,
                            modifiedDate: values.contentModificationDate ?? Date(),
                            folderGroup: groupName
                        )
                    )
                }
            }
        }

        // Keep only the top 80 candidates per folder to keep memory tiny
        if records.count > 80 {
            records = Array(records.sorted { $0.sizeBytes > $1.sizeBytes }.prefix(80))
        }
        return (total, capped, count, records)
    }

    private static func sha256Stream(path: String) -> String? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunkCount: Int = autoreleasepool {
                let chunk = handle.readData(ofLength: 65_536)
                if !chunk.isEmpty {
                    hasher.update(data: chunk)
                }
                return chunk.count
            }
            if chunkCount == 0 { break }
        }
        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
