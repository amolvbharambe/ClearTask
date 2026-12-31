import Foundation
import IOKit
import IOKit.ps

struct BatteryHealthDetails {
    var hasBattery: Bool = false
    var chargePercent: Int = 100
    var isCharging: Bool = false
    var isOnACPower: Bool = true
    var cycleCount: Int? = nil
    var designCapacityMAh: Int? = nil
    var maxCapacityMAh: Int? = nil
    var conditionPercent: Int? = nil
    var livePower: LivePowerReading = LivePowerReading()
    var healthLabel: String = "Desktop / Wall Power"
    var note: String = "No internal battery detected on this Mac."
}

enum BatteryReader {
    /// Lightweight live wattage & adapter read via AppleSmartBattery (zero sudo).
    static func readLivePower() -> LivePowerReading {
        let matching = IOServiceMatching("AppleSmartBattery")
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != 0 else { return LivePowerReading() }
        defer { IOObjectRelease(service) }
        var propsRef: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = propsRef?.takeRetainedValue() as? [String: Any] else {
            return LivePowerReading()
        }
        return parseLivePower(from: dict)
    }

    private static func signedMilliAmps(from raw: Any?) -> Int64? {
        if let n = raw as? NSNumber {
            return Int64(bitPattern: n.uint64Value)
        }
        return nil
    }

    private static func nonNegativeInt(from raw: Any?) -> Int? {
        if let n = raw as? NSNumber {
            let v = n.int64Value
            return v >= 0 && v <= Int64(Int.max) ? Int(v) : nil
        }
        return nil
    }

    private static func parseLivePower(from dict: [String: Any]) -> LivePowerReading {
        let external = (dict["ExternalConnected"] as? Bool) ?? false
        let charging = (dict["IsCharging"] as? Bool) ?? false
        let voltageMV = nonNegativeInt(from: dict["Voltage"])
        let rawAmp = dict["InstantAmperage"] ?? dict["Amperage"]
        let ampMA = signedMilliAmps(from: rawAmp)
        let timeRem = nonNegativeInt(from: dict["TimeRemaining"])
        let updateEpoch: TimeInterval? = nonNegativeInt(from: dict["UpdateTime"]).map { TimeInterval($0) }

        var adapterWatts: Int? = nil
        if let adapter = dict["AdapterDetails"] as? [String: Any] {
            adapterWatts = nonNegativeInt(from: adapter["Watts"])
        }

        var systemLoadMW: Int64? = nil
        var systemPowerInMW: Int64? = nil
        var batteryPowerMW: Int64? = nil
        if let telemetry = dict["PowerTelemetryData"] as? [String: Any] {
            if let v = signedMilliAmps(from: telemetry["SystemLoad"]), v >= 0 && v < 500_000 {
                systemLoadMW = v
            }
            if let v = signedMilliAmps(from: telemetry["SystemPowerIn"]), v >= 0 && v < 500_000 {
                systemPowerInMW = v
            }
            if let v = signedMilliAmps(from: telemetry["BatteryPower"]), abs(v) < 500_000 {
                batteryPowerMW = v
            }
        }

        return TelemetryMath.computeLivePower(
            voltageMilliVolts: voltageMV,
            amperageMilliAmps: ampMA,
            telemetrySystemLoadMW: systemLoadMW,
            telemetrySystemPowerInMW: systemPowerInMW,
            telemetryBatteryPowerMW: batteryPowerMW,
            adapterRatedWatts: adapterWatts,
            timeRemainingMinutes: timeRem,
            isExternalConnected: external,
            isCharging: charging,
            lastUpdatedEpochSeconds: updateEpoch
        )
    }

    static func readDetails() -> BatteryHealthDetails {
        var details = BatteryHealthDetails()

        // 1. Live power source state via IOKit.ps (measured)
        if let infoRef = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let listRef = IOPSCopyPowerSourcesList(infoRef)?.takeRetainedValue() as? [CFTypeRef] {
            for ps in listRef {
                guard let desc = IOPSGetPowerSourceDescription(infoRef, ps)?.takeUnretainedValue() as? [String: Any] else {
                    continue
                }
                let type = desc[kIOPSTypeKey as String] as? String
                if type == kIOPSInternalBatteryType as String {
                    details.hasBattery = true
                    let current = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 0
                    let maxCap = max(1, desc[kIOPSMaxCapacityKey as String] as? Int ?? 100)
                    details.chargePercent = min(100, max(0, Int((Double(current) / Double(maxCap)) * 100.0)))
                    details.isCharging = desc[kIOPSIsChargingKey as String] as? Bool ?? false
                    let state = desc[kIOPSPowerSourceStateKey as String] as? String ?? kIOPSACPowerValue as String
                    details.isOnACPower = state == (kIOPSACPowerValue as String)
                    details.healthLabel = "Healthy (details limited)"
                    details.note = "Live charge read via Apple IOKit Power Sources."
                    break
                }
            }
        }

        guard details.hasBattery else {
            return details
        }

        // 2. Hardware cycle count & raw capacities via AppleSmartBattery (measured where exposed)
        let matching = IOServiceMatching("AppleSmartBattery")
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        if service != 0 {
            defer { IOObjectRelease(service) }
            var propsRef: Unmanaged<CFMutableDictionary>?
            if IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
               let dict = propsRef?.takeRetainedValue() as? [String: Any] {
                details.livePower = parseLivePower(from: dict)
                if let cycles = dict["CycleCount"] as? Int, cycles >= 0 {
                    details.cycleCount = cycles
                }
                if let design = dict["DesignCapacity"] as? Int, design > 100 {
                    details.designCapacityMAh = design
                }
                if let rawMax = dict["AppleRawMaxCapacity"] as? Int, rawMax > 100 {
                    details.maxCapacityMAh = rawMax
                } else if let maxCap = dict["MaxCapacity"] as? Int, maxCap > 100 {
                    details.maxCapacityMAh = maxCap
                }

                if let d = details.designCapacityMAh, let m = details.maxCapacityMAh, d > 0 {
                    let pct = min(100, max(0, Int(((Double(m) / Double(d)) * 100.0).rounded())))
                    details.conditionPercent = pct
                    if pct >= 80 {
                        details.healthLabel = "Healthy (\(pct)%)"
                    } else if pct >= 65 {
                        details.healthLabel = "Aging (\(pct)%)"
                    } else {
                        details.healthLabel = "Consider Service (\(pct)%)"
                    }
                    details.note = "Measured from AppleSmartBattery registry. Individual app Power Drain remains an estimate."
                }
            }
        }

        return details
    }
}
