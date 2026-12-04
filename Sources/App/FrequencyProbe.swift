import Foundation

/// Estimador de frecuencia por microbenchmark (cadena de ADD dependientes).
///
/// Limitaciones (importantes):
///  - EFECTO OBSERVADOR: la sonda carga el núcleo y el governor (CLPC) sube la frecuencia.
///    Mide "frecuencia alcanzable ahora", no la frecuencia del juego. Útil como indicador de throttling.
///  - No se puede fijar el núcleo. QoS userInteractive sesga a núcleo P; background sesga a E.
///    Si el resultado > 2.6 GHz, el hilo corrió con seguridad en un núcleo P.
///  - Supone 1 ciclo por ADD dependiente. Calibra `cyclesPerAdd` en tu dispositivo (ver README).
final class FrequencyProbe {
    var slices = 2
    var iterationsPerSlice: UInt64 = 25_000   // ≈0.8 ms por rodaja a 4 GHz
    var cyclesPerAdd = 1.0

    func measure(qos: QualityOfService) -> [Double] {
        var out: [Double] = []
        let done = DispatchSemaphore(value: 0)
        let n = slices, it = iterationsPerSlice, c = cyclesPerAdd
        let thread = Thread {
            for _ in 0..<n { out.append(fp_measure_slice_ghz(it, c)) }
            done.signal()
        }
        thread.qualityOfService = qos
        thread.start()
        done.wait()
        return out.filter { $0 > 0 }
    }
}
