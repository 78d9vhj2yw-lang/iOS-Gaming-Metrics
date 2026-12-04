import Foundation

/// Métricas que iOS solo entrega a "Developer Services" (DVT, el mismo canal que usa Instruments):
/// GPU Device/Renderer/Tiler Utilization % y FPS de Core Animation de TODA la pantalla
/// (refleja la app en primer plano, p. ej. un juego). Las lee el companion y las sirve por HTTP.
struct ExternalMetrics: Decodable {
    var gpuDevice: Double?
    var gpuRenderer: Double?
    var gpuTiler: Double?
    var displayFps: Double?
    var ageS: Double?
    var source: String?
}

final class ExternalMetricsClient {
    private let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 1.0
        return URLSession(configuration: c)
    }()

    func fetch(host: String, token: String, completion: @escaping (Result<ExternalMetrics, Error>) -> Void) {
        let h = host.trimmingCharacters(in: .whitespaces)
        let full = h.hasPrefix("http") ? h : "http://\(h)"
        guard let url = URL(string: full),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              url.host != nil else {
            completion(.failure(URLError(.badURL))); return
        }
        var request = URLRequest(url: url.appendingPathComponent("metrics"), timeoutInterval: 2.0)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        session.dataTask(with: request) { data, response, error in
            if let error { completion(.failure(error)); return }
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                completion(.failure(URLError(.userAuthenticationRequired))); return
            }
            guard let data else { completion(.failure(URLError(.zeroByteResource))); return }
            let dec = JSONDecoder()
            dec.keyDecodingStrategy = .convertFromSnakeCase
            do { completion(.success(try dec.decode(ExternalMetrics.self, from: data))) }
            catch { completion(.failure(error)) }
        }.resume()
    }
}
