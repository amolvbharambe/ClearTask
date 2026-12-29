import Foundation

struct ScannedFileItem: Identifiable, Equatable {
    var id: String { path }
    let name: String
    let path: String
    let sizeBytes: UInt64
    let modifiedDate: Date
    let folderGroup: String
}

struct OldDownloadItem: Identifiable, Equatable {
    var id: String { item.path }
    let item: ScannedFileItem
    let ageDays: Int
    let ageBucket: String // "90+ days" or "30–89 days"
}

struct DuplicateGroup: Identifiable, Equatable {
    var id: String { sha256Hex }
    let sha256Hex: String
    let sizeBytes: UInt64
    let paths: [String]

    var wastedBytes: UInt64 {
        guard paths.count > 1 else { return 0 }
        return sizeBytes &* UInt64(paths.count - 1)
    }
}

enum StorageInsights {
    /// Returns the largest individual files sorted descending by size.
    static func topLargestFiles(_ files: [ScannedFileItem], limit: Int = 15) -> [ScannedFileItem] {
        guard limit > 0 else { return [] }
        return Array(files.sorted {
            if $0.sizeBytes != $1.sizeBytes { return $0.sizeBytes > $1.sizeBytes }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }.prefix(limit))
    }

    /// Identifies files inside Downloads untouched for at least `minAgeDays`.
    static func findOldDownloads(
        _ files: [ScannedFileItem],
        now: Date = Date(),
        minAgeDays: Int = 30
    ) -> [OldDownloadItem] {
        var results: [OldDownloadItem] = []
        for f in files where f.folderGroup == "Downloads" {
            let ageDays = max(0, Int(now.timeIntervalSince(f.modifiedDate) / 86400.0))
            if ageDays >= minAgeDays {
                let bucket = ageDays >= 90 ? "90+ days" : "30–89 days"
                results.append(OldDownloadItem(item: f, ageDays: ageDays, ageBucket: bucket))
            }
        }
        return results.sorted {
            if $0.item.sizeBytes != $1.item.sizeBytes { return $0.item.sizeBytes > $1.item.sizeBytes }
            return $0.ageDays > $1.ageDays
        }
    }

    /// Pre-groups candidate files >= `minBytes` that share an identical byte size
    /// so SHA-256 hashing runs only when duplicates are actually possible.
    static func candidateDuplicateSizes(
        _ files: [ScannedFileItem],
        minBytes: UInt64 = 1_048_576,
        maxBytes: UInt64 = 250 * 1_048_576
    ) -> [UInt64: [ScannedFileItem]] {
        let eligible = files.filter { $0.sizeBytes >= minBytes && $0.sizeBytes <= maxBytes }
        let grouped = Dictionary(grouping: eligible, by: { $0.sizeBytes })
        return grouped.filter { $0.value.count >= 2 }
    }

    /// Groups verified identical SHA-256 hashes (2+ paths) sorted by recoverable space.
    static func groupDuplicatesByHash(
        _ hashed: [(path: String, sizeBytes: UInt64, sha256: String)]
    ) -> [DuplicateGroup] {
        let byHash = Dictionary(grouping: hashed, by: { $0.sha256 })
        var groups: [DuplicateGroup] = []
        for (hash, entries) in byHash where entries.count >= 2 {
            let uniquePaths = Array(Set(entries.map { $0.path })).sorted()
            guard uniquePaths.count >= 2 else { continue }
            let size = entries.first?.sizeBytes ?? 0
            groups.append(DuplicateGroup(sha256Hex: hash, sizeBytes: size, paths: uniquePaths))
        }
        return groups.sorted { $0.wastedBytes > $1.wastedBytes }
    }

    /// Human-readable scan completeness label distinguishing folder caps from duplicate-hash caps.
    static func scanCompletenessLabel(
        wasFolderCapped: Bool,
        wasDuplicateHashCapped: Bool,
        duplicateFilesHashed: Int
    ) -> String {
        switch (wasFolderCapped, wasDuplicateHashCapped) {
        case (false, false):
            return "Complete scan of readable home folders"
        case (true, false):
            return "Partial scan (25,000-file folder cap reached)"
        case (false, true):
            return "Partial duplicate check (\(duplicateFilesHashed)-file SHA-256 cap reached)"
        case (true, true):
            return "Partial scan (folder & \(duplicateFilesHashed)-file SHA-256 caps reached)"
        }
    }
}
