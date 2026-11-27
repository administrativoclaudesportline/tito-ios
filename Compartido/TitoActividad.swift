import ActivityKit
import AppIntents
import Foundation

/// Datos de la "actividad en vivo" de Tito (lo que se ve en la isla dinámica y en la pantalla bloqueada).
struct TitoAtributos: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// "trabajando", "listo", "error", "permiso" o "hola"
        var estado: String
        var mensaje: String
        var progreso: Double
        /// Tarea que se está haciendo (si hay)
        var titulo: String?
        /// Tareas que se pueden lanzar desde la isla
        var tareas: [String]?
    }

    var titulo: String
}

/// Botón de la isla dinámica: le pide al PC que haga una tarea sin abrir la app.
struct EjecutarTareaIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Hacer una tarea de Tito"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Tarea")
    var nombre: String

    init() {}

    init(nombre: String) {
        self.nombre = nombre
    }

    func perform() async throws -> some IntentResult {
        #if TITO_APP
        await TitoModelo.compartido.ejecutarDesdeIsla(nombre)
        #endif
        return .result()
    }
}
