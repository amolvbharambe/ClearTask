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
    var healthLabel: String = "Desktop / Wall Power"
    var note: String = "No internal battery detected on this Mac."
}

enum BatteryReader {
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
