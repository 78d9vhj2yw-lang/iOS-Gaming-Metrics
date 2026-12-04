import Foundation
import UIKit

final class MetricsEngine: ObservableObject {
    @Published private(set) var snap = Snapshot()
    @Published private(set) var history: [Sample] = []        // últimos 240 (gráficas)
    private(set) var archive: [Sample] = []                    // hasta 7200 (≈1 h a 2 Hz) para exportar
    @Published var probeEnabled = UserDefaults.standard.bool(forKey: "probeEnabled") {
        didSet { UserDefaults.standard.set(probeEnabled, forKey: "probeEnabled") }
    }
    @Published var externalHost: String = UserDefaults.standard.string(forKey: "externalHost") ?? "" {
        didSet { UserDefaults.standard.set(externalHost, forKey: "externalHost") }
    }
    @Published var externalToken: String = UserDefaults.standard.string(forKey: "externalToken") ?? "" {
        didSet { UserDefaults.standard.set(externalToken, forKey: "externalToken") }
    }
    @Published private(set) var externalStatus = "Sin configurar"
    var onUpdate: ((Snapshot) -> Void)?

    private let queue = DispatchQueue(label: "metrics.sampler", qos: .utility)
    private let probe = FrequencyProbe()
    private let cpuReader = CPULoadReader()
    private let fps = FPSMeter()
    private let client = ExternalMetricsClient()
    private var timer: Timer?
    private var extTimer: Timer?
    private var latestExternal: ExternalMetrics?
    private var busy = false
    private let chartSamples = 240
    private let archiveSamples = 7200

    var archiveCount: Int { archive.count }

    func start() {
        guard timer == nil else { return }
        UIDevice.current.isBatteryMonitoringEnabled = true
        fps.start()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        let x = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in self?.pollExternal() }
        RunLoop.main.add(x, forMode: .common)
        extTimer = x
        tick()
    }

    private func pollExternal() {
        let host = externalHost
        guard !host.trimmingCharacters(in: .whitespaces).isEmpty else {
            latestExternal = nil; externalStatus = "Sin configurar"; return
        }
        let token = externalToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard token.count >= 24 else { externalStatus = "Falta un token válido (mínimo 24 caracteres)"; latestExternal = nil; return }
        client.fetch(host: host, token: token) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success(let m):
                    if let age = m.ageS, age >= 0, age < 3 {
                        self.latestExternal = m
                        self.externalStatus = "Conectado · \(m.source ?? "DVT")"
                    } else {
                        self.latestExternal = nil
                        self.externalStatus = "Companion alcanzado, pero sin datos recientes (¿túnel DVT / Modo Desarrollador?)"
                    }
                case .failure(let e):
                    self.latestExternal = nil
                    self.externalStatus = "Sin conexión: \(e.localizedDescription)"
                }
            }
        }
    }

    private func tick() {
        guard !busy else { return }
        busy = true
        let doProbe = probeEnabled
        let fpsNow = fps.fps
        let thermal = ProcessInfo.processInfo.thermalState.rawValue
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        let state = UIDevice.current.batteryState
        let charging = (state == .charging || state == .full)
        let ext = latestExternal

        queue.async { [weak self] in
            guard let self else { return }
            var s = Snapshot()
            s.thermalLevel = thermal
            s.lowPower = lowPower

            let loads = self.cpuReader.read()
            if !loads.isEmpty {
                s.cpuLoadPerCore = loads
                s.cpuLoadTotal = Reading(value: loads.reduce(0, +) / Double(loads.count), provenance: .real,
                                         note: "host_processor_info (incluye la propia sonda)")
            }

            let mem = MemoryReader.read()
            s.ramApp = Reading(value: mem.appMB, provenance: .real, note: "phys_footprint de esta app")
            s.ramUsedGB = Reading(value: mem.usedGB, provenance: .estimated, note: "active+wired+compressor; sistema completo")
            s.memoryBreakdown = mem.breakdown

            s.appFPS = Reading(value: fpsNow, provenance: .real, note: "Solo esta app, NO el juego")

            if let b = PrivateProbes.battery() {
                if let t = b.tempC { s.batteryTempC = Reading(value: t, provenance: .experimental, note: "IOPMPowerSource.Temperature") }
                if let w = b.watts, !charging {
                    s.batteryPowerW = Reading(value: w, provenance: .experimental, note: "V×I de batería: sistema completo, no solo CPU")
                } else if charging {
                    s.batteryPowerW = .unavailable("Cargando: no representa consumo")
                }
            }
            if let g = PrivateProbes.gpuUtilization() {
                s.gpuUtil = Reading(value: g, provenance: .experimental, note: "IOAccelerator.PerformanceStatistics")
            }

            // Fuente DVT (companion): REAL, tiene prioridad sobre las sondas experimentales.
            if let e = ext {
                if let g = e.gpuDevice { s.gpuUtil = Reading(value: g, provenance: .real, note: "DVT graphics · Device Utilization % (vía Mac)") }
                if let r = e.gpuRenderer { s.gpuRenderer = Reading(value: r, provenance: .real, note: "DVT · Renderer %") }
                if let t = e.gpuTiler { s.gpuTiler = Reading(value: t, provenance: .real, note: "DVT · Tiler %") }
                if let f = e.displayFps {
                    s.displayFPS = Reading(value: f, provenance: .real,
                                           note: "Core Animation FPS de la pantalla (app en primer plano). 0 = imagen estática")
                }
            }

            if doProbe {
                let p = self.probe.measure(qos: .utility)
                if let last = p.last {
                    s.pSlices = p
                    s.pClassGHz = Reading(value: last, provenance: .estimated, note: "Hilo QoS alto, ADD dependientes (supone 1 ciclo/ADD)")
                    s.headroomPct = last / A18Reference.pMaxGHz * 100
                }
                let e = self.probe.measure(qos: .background)
                if let last = e.last {
                    let onP = last > A18Reference.eCeilingGHz
                    s.eClassGHz = Reading(value: last, provenance: .estimated,
                                          note: onP ? ">2.6 GHz: el hilo corrió en núcleo P" : "QoS background: núcleo E probable, no garantizado")
                }
            } else {
                s.pClassGHz = .unavailable("Sonda desactivada")
                s.eClassGHz = .unavailable("Sonda desactivada")
            }

            DispatchQueue.main.async { self.apply(s) }
        }
    }

    private func apply(_ s: Snapshot) {
        snap = s
        let sample = Sample(t: Date(), pGHz: s.pClassGHz.value, eGHz: s.eClassGHz.value,
                            cpuPct: s.cpuLoadTotal.value ?? 0, ramGB: s.ramUsedGB.value ?? 0,
                            tempC: s.batteryTempC.value, thermal: s.thermalLevel,
                            gpuPct: s.gpuUtil.value, displayFPS: s.displayFPS.value)
        history.append(sample)
        if history.count > chartSamples { history.removeFirst(history.count - chartSamples) }
        archive.append(sample)
        if archive.count > archiveSamples { archive.removeFirst(archive.count - archiveSamples) }
        onUpdate?(s)
        busy = false
    }

    /// CSV con TODO el historial. Columnas vacías = dato no disponible en ese instante.
    func csv() -> String {
        let iso = ISO8601DateFormatter()
        func f(_ v: Double?, _ d: Int = 2) -> String { v.map { String(format: "%.\(d)f", $0) } ?? "" }
        var out = "time,p_ghz_est,e_ghz_est,cpu_pct,ram_used_gb_est,batt_temp_c_exp,thermal_state,gpu_pct,display_fps\n"
        for x in archive {
            out += "\(iso.string(from: x.t)),\(f(x.pGHz)),\(f(x.eGHz)),\(f(x.cpuPct,1)),\(f(x.ramGB)),\(f(x.tempC,1)),\(x.thermal),\(f(x.gpuPct,1)),\(f(x.displayFPS,0))\n"
        }
        return out
    }
}
