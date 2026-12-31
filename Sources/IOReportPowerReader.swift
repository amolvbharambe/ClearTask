import CoreFoundation
import Darwin
import Foundation

/// Optional zero-sudo live chip power reader backed by Apple's `libIOReport.dylib`
/// ("Energy Model" group: CPU / GPU / ANE / DRAM).
/// Loaded strictly via `dlopen` + `dlsym` at runtime so ClearTask never hard-links a private
/// library and falls back gracefully to `AppleSmartBattery` on Intel Macs or future macOS changes.
final class IOReportPowerReader {
    private typealias CopyChannelsFn = @convention(c) (
        CFString?, CFString?, UInt64, UInt64, UInt64
    ) -> Unmanaged<CFDictionary>?

    private typealias CreateSubscriptionFn = @convention(c) (
        UnsafeRawPointer?,
        CFMutableDictionary,
        UnsafeMutablePointer<Unmanaged<CFMutableDictionary>?>?,
        UInt64,
        CFTypeRef?
    ) -> Unmanaged<AnyObject>?

    private typealias CreateSamplesFn = @convention(c) (
        AnyObject, CFMutableDictionary, CFTypeRef?
    ) -> Unmanaged<CFDictionary>?

    private typealias CreateSamplesDeltaFn = @convention(c) (
        CFDictionary, CFDictionary, CFTypeRef?
    ) -> Unmanaged<CFDictionary>?

    private typealias IterateBlock = @convention(block) (CFDictionary) -> Int32

    private typealias IterateFn = @convention(c) (
        CFDictionary, IterateBlock
    ) -> Void

    private typealias ChannelGetStringFn = @convention(c) (
        CFDictionary
    ) -> Unmanaged<CFString>?

    private typealias SimpleGetIntFn = @convention(c) (
        CFDictionary, Int32
    ) -> Int64

    private let createSamples: CreateSamplesFn?
    private let createSamplesDelta: CreateSamplesDeltaFn?
    private let iterate: IterateFn?
    private let getGroup: ChannelGetStringFn?
    private let getChannelName: ChannelGetStringFn?
    private let getUnitLabel: ChannelGetStringFn?
    private let getSimpleInt: SimpleGetIntFn?

    private var subscription: AnyObject?
    private var subbedChannels: CFMutableDictionary?
    private var prevSample: CFDictionary?
    private var prevMonotonic: TimeInterval?

    let isSupported: Bool
    let statusMessage: String

    init() {
        #if !arch(arm64)
        self.createSamples = nil
        self.createSamplesDelta = nil
        self.iterate = nil
        self.getGroup = nil
        self.getChannelName = nil
        self.getUnitLabel = nil
        self.getSimpleInt = nil
        self.isSupported = false
        self.statusMessage = "Live Chip mode requires Apple Silicon — showing System Load (~60s AC)."
        return
        #else
        guard let handle = dlopen("/usr/lib/libIOReport.dylib", RTLD_LAZY),
              let pCopy = dlsym(handle, "IOReportCopyChannelsInGroup"),
              let pSub = dlsym(handle, "IOReportCreateSubscription"),
              let pSamples = dlsym(handle, "IOReportCreateSamples"),
              let pDelta = dlsym(handle, "IOReportCreateSamplesDelta"),
              let pIter = dlsym(handle, "IOReportIterate"),
              let pGroup = dlsym(handle, "IOReportChannelGetGroup"),
              let pName = dlsym(handle, "IOReportChannelGetChannelName"),
              let pUnit = dlsym(handle, "IOReportChannelGetUnitLabel"),
              let pVal = dlsym(handle, "IOReportSimpleGetIntegerValue") else {
            self.createSamples = nil
            self.createSamplesDelta = nil
            self.iterate = nil
            self.getGroup = nil
            self.getChannelName = nil
            self.getUnitLabel = nil
            self.getSimpleInt = nil
            self.isSupported = false
            self.statusMessage = "IOReport unavailable on this macOS version — showing System Load (~60s AC)."
            return
        }

        let copyFn = unsafeBitCast(pCopy, to: CopyChannelsFn.self)
        let subFn = unsafeBitCast(pSub, to: CreateSubscriptionFn.self)
        self.createSamples = unsafeBitCast(pSamples, to: CreateSamplesFn.self)
        self.createSamplesDelta = unsafeBitCast(pDelta, to: CreateSamplesDeltaFn.self)
        self.iterate = unsafeBitCast(pIter, to: IterateFn.self)
        self.getGroup = unsafeBitCast(pGroup, to: ChannelGetStringFn.self)
        self.getChannelName = unsafeBitCast(pName, to: ChannelGetStringFn.self)
        self.getUnitLabel = unsafeBitCast(pUnit, to: ChannelGetStringFn.self)
        self.getSimpleInt = unsafeBitCast(pVal, to: SimpleGetIntFn.self)

        guard let rawRef = copyFn("Energy Model" as CFString, nil, 0, 0, 0) else {
            self.isSupported = false
            self.statusMessage = "Energy Model channels unavailable — showing System Load (~60s AC)."
            return
        }
        let rawDict = rawRef.takeRetainedValue()
        guard CFDictionaryGetCount(rawDict) > 0,
              let mutableDict = CFDictionaryCreateMutableCopy(kCFAllocatorDefault, 0, rawDict) else {
            self.isSupported = false
            self.statusMessage = "No Energy Model channels exposed — showing System Load (~60s AC)."
            return
        }

        var subbedOut: Unmanaged<CFMutableDictionary>? = nil
        guard let subRef = subFn(nil, mutableDict, &subbedOut, 0, nil) else {
            self.isSupported = false
            self.statusMessage = "Could not subscribe to IOReport — showing System Load (~60s AC)."
            return
        }
        self.subscription = subRef.takeRetainedValue()
        guard let subbedDict = subbedOut?.takeRetainedValue() else {
            self.subscription = nil
            self.isSupported = false
            self.statusMessage = "Empty IOReport channel map — showing System Load (~60s AC)."
            return
        }
        self.subbedChannels = subbedDict
        self.isSupported = true
        self.statusMessage = "Live Chip Power active (IOReport • zero sudo)"
        #endif
    }

    func resetBaseline() {
        prevSample = nil
        prevMonotonic = nil
    }

    func sample(nowMonotonic: TimeInterval, now: Date = Date()) -> (reading: ChipPowerReading?, statusNote: String) {
        guard isSupported,
              let sub = subscription,
              let subbed = subbedChannels,
              let createSamples = createSamples,
              let createSamplesDelta = createSamplesDelta,
              let iterate = iterate,
              let getGroup = getGroup,
              let getChannelName = getChannelName,
              let getUnitLabel = getUnitLabel,
              let getSimpleInt = getSimpleInt else {
            return (nil, statusMessage)
        }

        guard let currRef = createSamples(sub, subbed, nil) else {
            return (nil, "Waiting for IOReport sample — showing System Load (~60s AC).")
        }
        let current = currRef.takeRetainedValue()

        guard let prev = prevSample, let prevMono = prevMonotonic else {
            prevSample = current
            prevMonotonic = nowMonotonic
            return (nil, "Calibrating live chip power...")
        }

        let dt = nowMonotonic - prevMono
        if dt <= 0.2 {
            return (nil, "Calibrating live chip power...")
        }
        if dt > 120.0 {
            prevSample = current
            prevMonotonic = nowMonotonic
            return (nil, "Re-calibrating live chip power after pause/sleep...")
        }

        prevSample = current
        prevMonotonic = nowMonotonic

        guard let deltaRef = createSamplesDelta(prev, current, nil) else {
            return (nil, "Waiting for next IOReport delta...")
        }
        let delta = deltaRef.takeRetainedValue()

        var cpuW: Double? = nil
        var gpuW: Double? = nil
        var aneW: Double? = nil
        var dramW: Double? = nil

        iterate(delta) { channel in
            if let grpRef = getGroup(channel) {
                let grp = grpRef.takeUnretainedValue() as String
                if grp != "Energy Model" { return 0 }
            }
            guard let nameRef = getChannelName(channel),
                  let unitRef = getUnitLabel(channel) else {
                return 0
            }
            let name = nameRef.takeUnretainedValue() as String
            guard let rail = TelemetryMath.classifyIOReportEnergyChannel(name: name) else {
                return 0
            }
            let unit = unitRef.takeUnretainedValue() as String
            let rawVal = getSimpleInt(channel, 0)
            guard let watts = TelemetryMath.energyDeltaToWatts(value: rawVal, unitLabel: unit, dt: dt) else {
                return 0
            }
            switch rail {
            case .cpu:
                if cpuW == nil { cpuW = watts }
            case .gpu:
                if gpuW == nil { gpuW = watts }
            case .ane:
                if aneW == nil { aneW = watts }
            case .dram:
                if dramW == nil { dramW = watts }
            }
            return 0
        }

        guard let reading = TelemetryMath.buildChipPowerReading(
            cpuWatts: cpuW,
            gpuWatts: gpuW,
            aneWatts: aneW,
            dramWatts: dramW,
            dt: dt,
            now: now
        ) else {
            return (nil, "Energy Model returned no top-level rails — showing System Load (~60s AC).")
        }

        if reading.isGPUOnlyRestricted {
            return (reading, String(format: "Live GPU %.2f W • CPU/ANE/DRAM restricted by macOS (showing System Load)", reading.gpuWatts))
        }
        if reading.isCPURestricted {
            return (reading, "IOReport CPU/ANE/DRAM restricted by macOS — showing System Load (~60s AC)")
        }
        return (reading, String(format: "Live Chip (CPU+GPU+ANE) • %.1fs window", dt))
    }
}
