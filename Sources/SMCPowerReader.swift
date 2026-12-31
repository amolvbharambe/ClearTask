import Foundation
import IOKit

/// Read-only live system wattage reader using AppleSMC (`PSTR` = total whole-Mac power,
/// `PDTR` = DC-in / wall adapter power). Runs with zero sudo and zero private entitlements.
/// Exact 80-byte SMCKeyData layout verified on Apple Silicon (`data8` @ 42, `bytes` @ 48).
/// Falls back cleanly to nil on Intel Macs, VMs, or if AppleSMC denies access.
final class SMCPowerReader {
    private struct SMCVers {
        var major: UInt8 = 0
        var minor: UInt8 = 0
        var build: UInt8 = 0
        var reserved: UInt8 = 0
        var release: UInt16 = 0
    }

    private struct SMCPLimit {
        var version: UInt16 = 0
        var length: UInt16 = 0
        var cpuPLimit: UInt32 = 0
        var gpuPLimit: UInt32 = 0
        var memPLimit: UInt32 = 0
    }

    private struct SMCKeyInfo {
        var dataSize: UInt32 = 0
        var dataType: UInt32 = 0
        var dataAttributes: UInt8 = 0
        var pad1: UInt8 = 0
        var pad2: UInt8 = 0
        var pad3: UInt8 = 0
    }

    private struct SMCKeyData {
        var key: UInt32 = 0
        var vers = SMCVers()
        var pLimitData = SMCPLimit()
        var keyInfo = SMCKeyInfo()
        var result: UInt8 = 0
        var status: UInt8 = 0
        var data8: UInt8 = 0
        var pad: UInt8 = 0
        var data32: UInt32 = 0
        var bytes: (
            UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
            UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
            UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
            UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8
        ) = (
            0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0
        )
    }

    private struct CachedKeyMeta {
        let keyCode: UInt32
        let dataSize: UInt32
        let dataType: String
    }

    private var service: io_service_t = 0
    private var connection: io_connect_t = 0
    private var keyCache: [String: CachedKeyMeta] = [:]
    private var missingKeys = Set<String>()

    let isSupported: Bool

    init() {
        #if !arch(arm64)
        self.isSupported = false
        return
        #else
        guard MemoryLayout<SMCKeyData>.stride == 80,
              MemoryLayout<SMCKeyData>.offset(of: \.data8) == 42,
              MemoryLayout<SMCKeyData>.offset(of: \.bytes) == 48 else {
            self.isSupported = false
            return
        }
        let svc = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard svc != 0 else {
            self.isSupported = false
            return
        }
        var conn: io_connect_t = 0
        let res = IOServiceOpen(svc, mach_task_self_, 0, &conn)
        guard res == kIOReturnSuccess, conn != 0 else {
            IOObjectRelease(svc)
            self.isSupported = false
            return
        }
        self.service = svc
        self.connection = conn
        self.isSupported = true
        #endif
    }

    deinit {
        if connection != 0 {
            IOServiceClose(connection)
        }
        if service != 0 {
            IOObjectRelease(service)
        }
    }

    func read(now: Date = Date()) -> SMCPowerReading? {
        guard isSupported, connection != 0 else { return nil }
        let pstr = readFloatWatts(key: "PSTR")
        let pdtr = readFloatWatts(key: "PDTR")
        let reading = SMCPowerReading(systemTotalWatts: pstr, dcInWatts: pdtr, updatedAt: now)
        return reading.isAvailable ? reading : nil
    }

    private func readFloatWatts(key: String) -> Double? {
        guard !missingKeys.contains(key) else { return nil }
        let meta: CachedKeyMeta
        if let cached = keyCache[key] {
            meta = cached
        } else {
            guard let loaded = loadKeyMeta(key: key) else {
                missingKeys.insert(key)
                return nil
            }
            keyCache[key] = loaded
            meta = loaded
        }

        var inp = SMCKeyData()
        var out = SMCKeyData()
        inp.key = meta.keyCode
        inp.keyInfo.dataSize = meta.dataSize
        inp.data8 = 5 // SMC_CMD_READ_BYTES
        var outSize = MemoryLayout<SMCKeyData>.stride
        let kr = IOConnectCallStructMethod(
            connection,
            2, // KERNEL_INDEX_SMC
            &inp,
            MemoryLayout<SMCKeyData>.stride,
            &out,
            &outSize
        )
        guard kr == kIOReturnSuccess, out.result == 0 else { return nil }
        let raw = withUnsafeBytes(of: &out.bytes) { Array($0.prefix(Int(meta.dataSize))) }
        return TelemetryMath.decodeSMCFloatWatts(bytes: raw, dataType: meta.dataType)
    }

    private func loadKeyMeta(key: String) -> CachedKeyMeta? {
        let code = Self.fourCC(key)
        var inp = SMCKeyData()
        var out = SMCKeyData()
        inp.key = code
        inp.data8 = 9 // SMC_CMD_READ_KEYINFO
        var outSize = MemoryLayout<SMCKeyData>.stride
        let kr = IOConnectCallStructMethod(
            connection,
            2, // KERNEL_INDEX_SMC
            &inp,
            MemoryLayout<SMCKeyData>.stride,
            &out,
            &outSize
        )
        guard kr == kIOReturnSuccess, out.result == 0, out.keyInfo.dataSize == 4 else {
            return nil
        }
        let dataType = Self.fourCCString(out.keyInfo.dataType)
        guard dataType == "flt " else {
            return nil
        }
        return CachedKeyMeta(
            keyCode: code,
            dataSize: out.keyInfo.dataSize,
            dataType: dataType
        )
    }

    private static func fourCC(_ s: String) -> UInt32 {
        s.utf8.reduce(0) { ($0 << 8) | UInt32($1) }
    }

    private static func fourCCString(_ v: UInt32) -> String {
        let bytes = [
            UInt8((v >> 24) & 0xff),
            UInt8((v >> 16) & 0xff),
            UInt8((v >> 8) & 0xff),
            UInt8(v & 0xff)
        ]
        return String(bytes: bytes, encoding: .ascii) ?? "????"
    }
}
