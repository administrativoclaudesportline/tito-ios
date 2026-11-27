import Foundation

/// Una tarea que existe en el Tito del PC.
struct TareaPC: Codable, Identifiable, Hashable {
    var nombre: String
    var frases: [String]?
    var id: String { nombre }
}

struct EstadoPC: Codable {
    var conectado: Bool
    var tareas: [TareaPC]
}

struct RespuestaOrden: Codable {
    var id: Int
}

struct Orden: Codable {
    var id: Int
    var tarea: String
    var estado: String
    var mensaje: String?
    var progreso: Double?
}

/// Un archivo encontrado en el PC.
struct ArchivoPC: Codable, Identifiable, Hashable {
    var nombre: String
    var ruta: String
    var carpeta: String
    var tamano: Int
    var fecha: String
    var id: String { ruta }

    var tamanoTexto: String {
        ByteCountFormatter.string(fromByteCount: Int64(tamano), countStyle: .file)
    }

    var icono: String {
        let n = nombre.lowercased()
        if n.hasSuffix(".xlsx") || n.hasSuffix(".xls") || n.hasSuffix(".xlsm") || n.hasSuffix(".csv") { return "tablecells" }
        if n.hasSuffix(".pdf") { return "doc.richtext" }
        if n.hasSuffix(".docx") || n.hasSuffix(".doc") { return "doc.text" }
        if n.hasSuffix(".jpg") || n.hasSuffix(".jpeg") || n.hasSuffix(".png") || n.hasSuffix(".heic") { return "photo" }
        if n.hasSuffix(".pbix") || n.hasSuffix(".pbip") { return "chart.bar.xaxis" }
        if n.hasSuffix(".zip") { return "doc.zipper" }
        return "doc"
    }
}

struct PedidoBusqueda: Codable {
    var estado: String
    var mensaje: String?
    var resultado: [ArchivoPC]?
}

struct InfoArchivo: Codable {
    var nombre: String
    var tamano: Int
}

struct PedidoArchivo: Codable {
    var estado: String
    var mensaje: String?
    var resultado: InfoArchivo?
}

enum ErrorPuente: LocalizedError {
    case sinConfigurar
    case servidor(Int)

    var errorDescription: String? {
        switch self {
        case .sinConfigurar: return "Falta conectar Tito con el PC (toca el engranaje)."
        case .servidor(let codigo): return "El puente respondió con error \(codigo)."
        }
    }
}

/// Habla con el puente de Cloudflare (el punto de encuentro con el PC).
struct Puente {
    static let claveURL = "tito.url"
    static let claveToken = "tito.token"

    var url: String
    var token: String

    static var guardado: Puente? {
        let d = UserDefaults.standard
        guard let u = d.string(forKey: claveURL), !u.isEmpty,
              let t = d.string(forKey: claveToken), !t.isEmpty else { return nil }
        return Puente(url: u, token: t)
    }

    static func guardar(url: String, token: String) {
        let d = UserDefaults.standard
        d.set(url.trimmingCharacters(in: .whitespacesAndNewlines), forKey: claveURL)
        d.set(token.trimmingCharacters(in: .whitespacesAndNewlines), forKey: claveToken)
    }

    func pedir<T: Decodable>(_ ruta: String, metodo: String = "GET", cuerpo: [String: Any]? = nil) async throws -> T {
        var base = url
        while base.hasSuffix("/") { base.removeLast() }
        guard let direccion = URL(string: base + ruta) else { throw ErrorPuente.sinConfigurar }
        var req = URLRequest(url: direccion, timeoutInterval: 15)
        req.httpMethod = metodo
        req.setValue(token, forHTTPHeaderField: "x-tito-token")
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        if let cuerpo {
            req.httpBody = try JSONSerialization.data(withJSONObject: cuerpo)
        }
        let (datos, respuesta) = try await URLSession.shared.data(for: req)
        if let http = respuesta as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw ErrorPuente.servidor(http.statusCode)
        }
        return try JSONDecoder().decode(T.self, from: datos)
    }

    /// Descarga los bytes de un archivo que el PC subió al puente.
    func descargar(_ id: Int) async throws -> Data? {
        var base = url
        while base.hasSuffix("/") { base.removeLast() }
        guard let direccion = URL(string: base + "/descarga/\(id)") else { throw ErrorPuente.sinConfigurar }
        var req = URLRequest(url: direccion, timeoutInterval: 120)
        req.setValue(token, forHTTPHeaderField: "x-tito-token")
        let (datos, respuesta) = try await URLSession.shared.data(for: req)
        if let http = respuesta as? HTTPURLResponse {
            if http.statusCode == 404 { return nil }
            if !(200..<300).contains(http.statusCode) { throw ErrorPuente.servidor(http.statusCode) }
        }
        return datos
    }
}

/// Busca la tarea que mejor coincide con lo que dijo Rafa.
enum Interprete {
    static let vacias: Set<String> = ["tito", "oye", "por", "favor", "el", "la", "los", "las", "de", "del",
                                      "que", "me", "un", "una", "y", "a", "al", "en", "con", "hazme", "haz",
                                      "puedes", "quiero", "necesito", "lo", "le", "se", "mi", "mis", "porfa"]
    static let genericas: Set<String> = ["actualiza", "actualizar", "actualizame", "actualizes", "pbi",
                                         "informe", "reporte", "corre", "ejecuta", "abre"]

    static func palabras(_ texto: String) -> [String] {
        let base = texto.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es"))
        let limpio = String(base.map { $0.isLetter || $0.isNumber ? $0 : " " })
        return limpio.split(separator: " ").map(String.init).filter { !vacias.contains($0) }
    }

    static func puntaje(_ dicho: Set<String>, _ candidato: String) -> Double {
        let objetivo = Set(palabras(candidato))
        guard !objetivo.isEmpty else { return 0 }
        var p = 0.0
        for w in objetivo where dicho.contains(w) {
            p += genericas.contains(w) ? 0.5 : 2
        }
        // Coincidencias parciales (por ejemplo "conciliacion" vs "conciliaciones")
        for w in objetivo where !dicho.contains(w) && w.count >= 5 && !genericas.contains(w) {
            if dicho.contains(where: { $0.count >= 5 && ($0.hasPrefix(String(w.prefix(5))) || w.hasPrefix(String($0.prefix(5)))) }) {
                p += 1.2
            }
        }
        return p / (1 + Double(objetivo.count) * 0.1)
    }

    /// ¿Rafa está pidiendo un archivo? ("búscame el archivo…", "pásame el excel…")
    static func esBusqueda(_ texto: String) -> Bool {
        let base = texto.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es"))
        let claves = ["busca", "encuentra", "pasame", "mandame", "enviame", "traeme", "archivo", "documento"]
        return claves.contains { base.contains($0) }
    }

    static func mejor(para texto: String, en tareas: [TareaPC]) -> TareaPC? {
        let dicho = Set(palabras(texto))
        var mejor: (TareaPC, Double)?
        for t in tareas {
            let candidatos = [t.nombre] + (t.frases ?? [])
            let p = candidatos.map { puntaje(dicho, $0) }.max() ?? 0
            if p > (mejor?.1 ?? 0) { mejor = (t, p) }
        }
        guard let m = mejor, m.1 >= 1.5 else { return nil }
        return m.0
    }
}
