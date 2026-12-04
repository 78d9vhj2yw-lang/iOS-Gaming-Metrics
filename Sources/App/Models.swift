import Foundation

/// Origen de cada dato. La UI SIEMPRE muestra esta etiqueta junto al valor.
enum Provenance: String {
    case real = "REAL"                 // lectura directa de una API del sistema
    case estimated = "ESTIMADO"        // derivado / medido indirectamente
    case experimental = "EXPERIMENTAL" // API no documentada; puede fallar
    case unavailable = "N/D"           // no obtenible en este dispositivo/modo
}

struct Reading {
    var value: Double?
    var provenance: Provenance
    var note: String
    static func unavailable(_ note: String) -> Reading { Reading(value: nil, provenance: .unavailable, note: note) }
}

/// Referencias NO oficiales (Apple no publica frecuencias). Solo para escalar gauges.
enum A18Reference {
    static let pMaxGHz = 4.05        // reportado por medios; no oficial
    static let eMaxGHz = 2.42        // fuentes discrepan (2.3–2.42)
    static let eCeilingGHz = 2.6     // por encima de esto el hilo SEGURO corrió en un núcleo P
}

struct MemoryBreakdown {
    var activeGB: Double
    var inactiveGB: Double
    var wiredGB: Double
    var compressedGB: Double
    var freeGB: Double
    var appMB: Double
    var totalGB: Double
}

struct Snapshot {
    var pClassGHz = Reading.unavailable("Sin medir")
    var eClassGHz = Reading.unavailable("Sin medir")
    var pSlices: [Double] = []
    var headroomPct: Double?
    var cpuLoadPerCore: [Double] = []
    var cpuLoadTotal = Reading.unavailable("Sin medir")
    var ramApp = Reading.unavailable("Sin medir")
    var ramUsedGB = Reading.unavailable("Sin medir")
    var memoryBreakdown: MemoryBreakdown?
    var ramTotalGB: Double = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
    var thermalLevel: Int = 0
    var lowPower = false
    var batteryTempC = Reading.unavailable("Requiere PRIVATE_PROBES (IOKit)")
    var batteryPowerW = Reading.unavailable("Requiere PRIVATE_PROBES (IOKit)")
    var gpuUtil = Reading.unavailable("Requiere fuente DVT (companion en Mac) o PRIVATE_PROBES")
    var gpuRenderer = Reading.unavailable("Requiere fuente DVT")
    var gpuTiler = Reading.unavailable("Requiere fuente DVT")
    var displayFPS = Reading.unavailable("Requiere fuente DVT (companion en Mac)")
    var gpuGHz = Reading.unavailable("iOS no expone frecuencia de GPU")
    var appFPS = Reading.unavailable("Sin medir")

    var thermalName: String { ["NOMINAL", "FAIR", "SERIOUS", "CRITICAL"][min(max(thermalLevel, 0), 3)] }
}

struct Sample: Identifiable {
    let id = UUID()
    let t: Date
    var pGHz: Double?
    var eGHz: Double?
    var cpuPct: Double
    var ramGB: Double
    var tempC: Double?
    var thermal: Int
    var gpuPct: Double?
    var displayFPS: Double?
}
