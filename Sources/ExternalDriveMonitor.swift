import Foundation

struct ExternalDriveInfo: Identifiable {
    let id: String // volume path
    let name: String
    let path: String
    let totalBytes: UInt64
    let freeBytes: UInt64
    let isRemovable: Bool

    var freePercent: Double {
        guard totalBytes > 0 else { return 100 }
        return min(100, (Double(freeBytes) / Double(totalBytes)) * 100.0)
    }

    var isVeryLow: Bool { freePercent < 5.0 || freeBytes < 2_000_000_000 }
    var isLow: Bool { freePercent < 15.0 || freeBytes < 10_000_000_000 }
}

enum ExternalDriveMonitor {
    /// Lists mounted external/removable volumes (USB drives, SD cards, external SSDs, mounted DMGs).
    /// Read-only — never auto-ejects or writes to any volume.
    static func scanMountedExternalDrives() -> [ExternalDriveInfo] {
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
        for url in urls {
            if url.path == "/" { continue }
            guard let vals = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            let isInternal = vals.volumeIsInternal ?? false
            let isRemovable = vals.volumeIsRemovable ?? false
            if isInternal && !isRemovable { continue }

            let total = UInt64(max(0, vals.volumeTotalCapacity ?? 0))
            guard total > 0 else { continue }
            let freeRaw = vals.volumeAvailableCapacityForImportantUsage ?? Int64(vals.volumeAvailableCapacity ?? 0)
            let free = UInt64(max(0, freeRaw))
            let name = vals.volumeName ?? url.lastPathComponent

            list.append(
                ExternalDriveInfo(
                    id: url.path,
                    name: name,
                    path: url.path,
                    totalBytes: total,
                    freeBytes: free,
                    isRemovable: isRemovable
                )
            )
        }
        return list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
