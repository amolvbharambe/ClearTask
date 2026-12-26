import Foundation

struct PersistedTrendPoint: Codable, Equatable {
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
}

/// Optional opt-in local 7-day trend store (10-minute downsampled buckets only).
/// OFF by default, capped to 1008 entries (~<200 KB), saved with 0600 permissions.
enum TrendPersistence {
    static let maxAgeSeconds: TimeInterval = 7 * 24 * 3600
    static let maxEntries: Int = 1008 // 7 days * 24 hours * 6 (10-min buckets)

    static var defaultFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return appSupport
            .appendingPathComponent("ClearTask", isDirectory: true)
            .appendingPathComponent("trends_7d.json", isDirectory: false)
    }

    static func prune(_ points: [PersistedTrendPoint], now: Date = Date()) -> [PersistedTrendPoint] {
        let cutoff = now.addingTimeInterval(-maxAgeSeconds)
        var filtered = points.filter { $0.timestamp >= cutoff }
        filtered.sort { $0.timestamp < $1.timestamp }
        if filtered.count > maxEntries {
            filtered = Array(filtered.suffix(maxEntries))
        }
        return filtered
    }

    static func encode(_ points: [PersistedTrendPoint], now: Date = Date()) -> Data? {
        let clean = prune(points, now: now)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(clean)
    }

    static func decode(from data: Data?, now: Date = Date()) -> [PersistedTrendPoint] {
        guard let data = data else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode([PersistedTrendPoint].self, from: data) else {
            return []
        }
        return prune(decoded, now: now)
    }

    static func load(from url: URL = defaultFileURL, now: Date = Date()) -> [PersistedTrendPoint] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return decode(from: data, now: now)
    }

    @discardableResult
    static func save(_ points: [PersistedTrendPoint], to url: URL = defaultFileURL, now: Date = Date()) -> Bool {
        guard let data = encode(points, now: now) else { return false }
        let fm = FileManager.default
        let dir = url.deletingLastPathComponent()
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try data.write(to: url, options: [.atomic])
            try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            return true
        } catch {
            return false
        }
    }

    static func delete(at url: URL = defaultFileURL) {
        try? FileManager.default.removeItem(at: url)
    }

    static func fileSizeBytes(at url: URL = defaultFileURL) -> UInt64 {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let num = attrs[.size] as? NSNumber else {
            return 0
        }
        return num.uint64Value
    }
}
