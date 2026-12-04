import Foundation
import UIKit
import Darwin

/// Utilización por núcleo (REAL): host_processor_info, delta entre lecturas.
final class CPULoadReader {
    private var prev: [[UInt32]] = []

    func read() -> [Double] {
        var numCPU: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let kr = host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &numCPU, &info, &infoCount)
        guard kr == KERN_SUCCESS, let info else { return [] }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                          vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride))
        }
        let states = Int(CPU_STATE_MAX)
        var cur: [[UInt32]] = []
        for i in 0..<Int(numCPU) {
            cur.append((0..<states).map { UInt32(bitPattern: info[i * states + $0]) })
        }
        let previous = prev
        prev = cur
        guard previous.count == cur.count else { return [] }
        return zip(previous, cur).map { p, c in
            let u = Double(c[Int(CPU_STATE_USER)] &- p[Int(CPU_STATE_USER)])
            let s = Double(c[Int(CPU_STATE_SYSTEM)] &- p[Int(CPU_STATE_SYSTEM)])
            let i = Double(c[Int(CPU_STATE_IDLE)] &- p[Int(CPU_STATE_IDLE)])
            let n = Double(c[Int(CPU_STATE_NICE)] &- p[Int(CPU_STATE_NICE)])
            let total = u + s + i + n
            return total > 0 ? (u + s + n) / total * 100 : 0
        }
    }
}

/// Memoria: huella de la app (REAL) y uso del sistema (ESTIMADO: active+wired+compressor).
enum MemoryReader {
    struct Result {
        var appMB: Double
        var usedGB: Double
        var breakdown: MemoryBreakdown?
    }

    static func read() -> Result {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        let app = kr == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0

        var vm = vm_statistics64_data_t()
        var vc = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let kr2 = withUnsafeMutablePointer(to: &vm) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(vc)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &vc)
            }
        }
        let page = Double(getpagesize())
        guard kr2 == KERN_SUCCESS else {
            return Result(appMB: app, usedGB: 0, breakdown: nil)
        }
        let gb = 1_073_741_824.0
        let active = Double(vm.active_count) * page / gb
        let inactive = Double(vm.inactive_count) * page / gb
        let wired = Double(vm.wire_count) * page / gb
        let compressed = Double(vm.compressor_page_count) * page / gb
        let free = Double(vm.free_count) * page / gb
        let used = active + wired + compressed
        let total = Double(ProcessInfo.processInfo.physicalMemory) / gb
        let breakdown = MemoryBreakdown(activeGB: active, inactiveGB: inactive,
                                         wiredGB: wired, compressedGB: compressed,
                                         freeGB: free, appMB: app, totalGB: total)
        return Result(appMB: app, usedGB: used, breakdown: breakdown)
    }
}

/// FPS de ESTA app vía CADisplayLink. No mide el FPS de otros juegos (iOS no lo permite).
final class FPSMeter: NSObject {
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    private var frames = 0
    private(set) var fps: Double = 0

    func start() {
        guard link == nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(step(_:)))
        l.add(to: .main, forMode: .common)
        link = l
    }

    @objc private func step(_ l: CADisplayLink) {
        if last == 0 { last = l.timestamp; return }
        frames += 1
        let dt = l.timestamp - last
        if dt >= 1 { fps = Double(frames) / dt; frames = 0; last = l.timestamp }
    }
}

/// Diagnóstico empírico: qué sysctl existen REALMENTE en tu iPhone (no asumimos nada).
enum SysctlDiagnostics {
    static func value(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        if size <= 8 {
            var v: UInt64 = 0
            for (i, b) in buf.prefix(size).enumerated() { v |= UInt64(b) << (8 * UInt64(i)) }
            return String(v)
        }
        return String(decoding: buf.prefix(while: { $0 != 0 }), as: UTF8.self)
    }

    static func report() -> [String] {
        let names = ["hw.machine", "hw.ncpu", "hw.perflevel0.logicalcpu", "hw.perflevel0.name",
                     "hw.perflevel1.logicalcpu", "hw.perflevel1.name",
                     "hw.cpufrequency", "hw.cpufrequency_max", "hw.cpufrequency_min",
                     "hw.tbfrequency", "hw.memsize", "hw.l2cachesize"]
        return names.map { "\($0) = \(value($0) ?? "no disponible")" }
    }
}
