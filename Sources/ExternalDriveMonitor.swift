import Foundation

struct ExternalDriveInfo: Identifiable {
    let id: String // volume path
    let name: String
    let path: String
    let totalBytes: UInt64
    let freeBytes: UInt64
    let isRemovable: Bool
    let isInternal: Bool

    init(
        id: String,
        name: String,
        path: String,
        totalBytes: UInt64,
        freeBytes: UInt64,
        isRemovable: Bool,
        isInternal: Bool = false
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.totalBytes = totalBytes
        self.freeBytes = freeBytes
        self.isRemovable = isRemovable
        self.isInternal = isInternal
    }

    var kindLabel: String {
        if isRemovable { return "Removable" }
        if isInternal { return "Internal" }
        return "External"
    }

    var freePercent: Double {
        guard totalBytes > 0 else { return 100 }
        return min(100, (Double(freeBytes) / Double(totalBytes)) * 100.0)
    }

    var isVeryLow: Bool { freePercent < 5.0 || freeBytes < 2_000_000_000 }
    var isLow: Bool { freePercent < 15.0 || freeBytes < 10_000_000_000 }
}

enum ExternalDriveMonitor {
    /// Lists all mounted disks (internal root + extra partitions + external/removable drives/DMGs),
    /// skipping duplicate APFS system firmlink mounts. Strictly read-only.
    static func scanAllMountedVolumes() -> [ExternalDriveInfo] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeIsInternalKey,
            .volumeIsRemovableKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return []
        }

        var list: [ExternalDriveInfo] = []
        var seenPaths = Set<String>()
        for url in urls {
            let path = url.path
            // Avoid duplicate internal APFS system volumes
            if path.hasPrefix("/System/Volumes/") { continue }
            if seenPaths.contains(path) { continue }
            guard let vals = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            let isInternal = vals.volumeIsInternal ?? (path == "/")
            let isRemovable = vals.volumeIsRemovable ?? false
            let total = UInt64(max(0, vals.volumeTotalCapacity ?? 0))
            guard total > 0 else { continue }
            let freeRaw = vals.volumeAvailableCapacityForImportantUsage ?? Int64(vals.volumeAvailableCapacity ?? 0)
            let free = UInt64(max(0, freeRaw))
            let fallbackName = path == "/" ? "Macintosh HD" : url.lastPathComponent
            let name = vals.volumeName ?? fallbackName

            seenPaths.insert(path)
            list.append(
                ExternalDriveInfo(
                    id: path,
                    name: name,
                    path: path,
                    totalBytes: total,
                    freeBytes: free,
                    isRemovable: isRemovable,
                    isInternal: isInternal
                )
            )
        }
        return list.sorted { a, b in
            if a.path == "/" { return true }
            if b.path == "/" { return false }
            if a.isInternal != b.isInternal { return a.isInternal && !b.isInternal }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    /// Lists mounted external/removable volumes (USB drives, SD cards, external SSDs, mounted DMGs).
    /// Read-only — never auto-ejects or writes to any volume.
    static func scanMountedExternalDrives() -> [ExternalDriveInfo] {
        scanAllMountedVolumes().filter { !$0.isInternal || $0.isRemovable }
    }
}
