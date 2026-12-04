import Foundation

struct PowerSourceInfo { var tempC: Double?; var watts: Double? }

/// Sondas EXPERIMENTALES vía IOKit cargado con dlopen/dlsym.
/// - Solo se compilan con la condición PRIVATE_PROBES (Debug). Riesgo de rechazo en App Store.
/// - NO verificado en iOS 18/26/27: si el sandbox lo bloquea, devuelven nil y la UI muestra N/D.
enum PrivateProbes {
#if PRIVATE_PROBES
    private typealias MatchingFn = @convention(c) (UnsafePointer<CChar>) -> Unmanaged<CFMutableDictionary>?
    private typealias GetServiceFn = @convention(c) (mach_port_t, CFDictionary?) -> UInt32
    private typealias CreatePropsFn = @convention(c) (UInt32, UnsafeMutablePointer<Unmanaged<CFMutableDictionary>?>?, CFAllocator?, UInt32) -> Int32
    private typealias ReleaseFn = @convention(c) (UInt32) -> Int32

    private static let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW)

    private static func properties(ofService name: String) -> [String: Any]? {
        guard let h = handle,
              let m = dlsym(h, "IOServiceMatching"),
              let g = dlsym(h, "IOServiceGetMatchingService"),
              let c = dlsym(h, "IORegistryEntryCreateCFProperties"),
              let r = dlsym(h, "IOObjectRelease") else { return nil }
        let matching = unsafeBitCast(m, to: MatchingFn.self)
        let getService = unsafeBitCast(g, to: GetServiceFn.self)
        let create = unsafeBitCast(c, to: CreatePropsFn.self)
        let release = unsafeBitCast(r, to: ReleaseFn.self)

        guard let dict = matching(name) else { return nil }
        let svc = getService(0, dict.takeUnretainedValue()) // consume la referencia de `dict`
        guard svc != 0 else { return nil }
        defer { _ = release(svc) }
        var props: Unmanaged<CFMutableDictionary>?
        guard create(svc, &props, nil, 0) == 0, let p = props else { return nil }
        return p.takeRetainedValue() as? [String: Any]
    }

    static func battery() -> PowerSourceInfo? {
        guard let p = properties(ofService: "IOPMPowerSource") else { return nil }
        var info = PowerSourceInfo()
        if let t = (p["Temperature"] as? NSNumber)?.doubleValue { info.tempC = t / 100 }
        if let v = (p["Voltage"] as? NSNumber)?.doubleValue,
           let a = (p["InstantAmperage"] as? NSNumber)?.int64Value {
            info.watts = abs(v * Double(a)) / 1_000_000 // mV * mA -> W
        }
        return info
    }

    static func gpuUtilization() -> Double? {
        guard let p = properties(ofService: "IOAccelerator"),
              let stats = p["PerformanceStatistics"] as? [String: Any] else { return nil }
        return (stats["Device Utilization %"] as? NSNumber)?.doubleValue
    }
#else
    static func battery() -> PowerSourceInfo? { nil }
    static func gpuUtilization() -> Double? { nil }
#endif
}
