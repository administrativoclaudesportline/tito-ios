import ActivityKit
import Foundation

/// Datos de la "actividad en vivo" de Tito (lo que se ve en la isla dinámica y en la pantalla bloqueada).
struct TitoAtributos: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// "trabajando", "listo", "error", "permiso" o "hola"
        var estado: String
        var mensaje: String
        var progreso: Double
    }

    /// Nombre de la tarea, por ejemplo "PBI Conciliación Bancaria"
    var titulo: String
}
