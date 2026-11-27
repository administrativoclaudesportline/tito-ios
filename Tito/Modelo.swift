import ActivityKit
import Foundation
import SwiftUI

enum Fase: Equatable {
    case saludo
    case escuchando
    case confirmar(TareaPC)
    case trabajando
    case listo
    case error
    case buscando
    case resultados
}

/// El cerebro de Tito en el iPhone.
@MainActor
final class TitoModelo: ObservableObject {
    static let compartido = TitoModelo()

    @Published var fase: Fase = .saludo
    @Published var mensaje = "¡Hola Rafa! ¿Qué hacemos?"
    @Published var oido = ""
    @Published var tareas: [TareaPC] = []
    @Published var pcConectado: Bool? = nil
    @Published var progreso: Double = 0
    @Published var hablando = false
    @Published var tareaActual = ""
    @Published var configurado = Puente.guardado != nil
    @Published var pidioEscuchar = false
    @Published var archivos: [ArchivoPC] = []
    @Published var archivoAbierto: URL?
    @Published var trayendo: String? = nil

    private let escucha = Oido()
    private let sonidos = Sonidos()
    private var actividad: Activity<TitoAtributos>?
    private var seguimiento: Task<Void, Never>?

    init() {
        actividad = Activity<TitoAtributos>.activities.first { $0.activityState == .active }
        escucha.alParcial = { [weak self] texto in self?.oido = texto }
        escucha.alTerminar = { [weak self] texto in self?.entendi(texto) }
    }

    var ocupado: Bool {
        if case .trabajando = fase { return true }
        return false
    }

    // MARK: - Enlaces (tito://escuchar, tito://config?url=…&token=…)

    func abrir(url: URL) {
        guard url.scheme == "tito" else { return }
        switch url.host {
        case "config":
            let partes = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let u = partes.first { $0.name == "url" }?.value ?? ""
            let t = partes.first { $0.name == "token" }?.value ?? ""
            if !u.isEmpty && !t.isEmpty {
                Puente.guardar(url: u, token: t)
                configurado = true
                decir("¡Listo! Ya estoy conectado con tu PC.", fase: .saludo)
                Task { await refrescarPC() }
            }
        default:
            pedirEscuchar()
        }
    }

    func pedirEscuchar() {
        pidioEscuchar = true
    }

    // MARK: - Hablar y escuchar

    func decir(_ texto: String, fase nueva: Fase? = nil) {
        if let nueva { fase = nueva }
        mensaje = texto
        hablando = true
        sonidos.balbucear(texto)
        let duracion = max(0.8, min(2.6, Double(texto.count) * 0.045))
        Task {
            try? await Task.sleep(nanoseconds: UInt64(duracion * 1_000_000_000))
            hablando = false
        }
    }

    func escuchar() {
        pidioEscuchar = false
        guard !ocupado, fase != .escuchando else { return }
        Task {
            guard await Oido.pedirPermisos() else {
                decir("Necesito permiso de micrófono y de voz. Actívalo en Ajustes → Tito.", fase: .error)
                return
            }
            oido = ""
            fase = .escuchando
            mensaje = "Te escucho…"
            do {
                try escucha.empezar()
            } catch {
                decir(error.localizedDescription, fase: .error)
            }
        }
        Task { await refrescarPC() }
    }

    func dejarDeEscuchar() {
        escucha.finalizar()
    }

    private func entendi(_ texto: String) {
        guard !texto.isEmpty else {
            decir("No te escuché bien. Toca el micrófono e inténtalo otra vez.", fase: .saludo)
            return
        }
        if Interprete.esBusqueda(texto) {
            buscarArchivo(texto)
            return
        }
        Task {
            if tareas.isEmpty { await refrescarPC() }
            if let t = Interprete.mejor(para: texto, en: tareas) {
                decir("¿Hago «\(t.nombre)»?", fase: .confirmar(t))
            } else if tareas.isEmpty {
                decir("No encontré tareas en el PC. ¿Está prendido y con Tito abierto?", fase: .error)
            } else {
                decir("Mmm, no encontré una tarea para «\(texto)». Elige una de la lista.", fase: .saludo)
            }
        }
    }

    // MARK: - PC

    func refrescarPC() async {
        guard let puente = Puente.guardado else { pcConectado = nil; return }
        do {
            let estado: EstadoPC = try await puente.pedir("/estado-pc")
            let cambiaron = estado.tareas != tareas
            tareas = estado.tareas
            pcConectado = estado.conectado
            if cambiaron && !ocupado && actividad != nil {
                mostrarEnIsla()
            }
        } catch {
            pcConectado = false
        }
    }

    func ejecutar(_ tarea: TareaPC) {
        guard let puente = Puente.guardado else {
            decir("Primero conéctame con el PC (toca el engranaje).", fase: .error)
            return
        }
        guard !ocupado else { return }
        tareaActual = tarea.nombre
        progreso = 0.02
        decir("¡Voy! Le pido al PC: \(tarea.nombre).", fase: .trabajando)
        sonidos.mantenerDespierto(true)
        mostrarEnIsla(estado: "trabajando", texto: "Enviando al PC…", progreso: 0.02, titulo: tarea.nombre)

        seguimiento?.cancel()
        seguimiento = Task {
            do {
                let r: RespuestaOrden = try await puente.pedir("/orden", metodo: "POST", cuerpo: ["tarea": tarea.nombre])
                try await seguir(orden: r.id, puente: puente, nombre: tarea.nombre)
            } catch {
                terminar(ok: false, texto: "No pude enviar la orden: \(error.localizedDescription)", nombre: tarea.nombre)
            }
        }
    }

    private func seguir(orden id: Int, puente: Puente, nombre: String) async throws {
        let inicio = Date()
        var ultimoMensaje = ""
        var fallos = 0
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            do {
                let o: Orden = try await puente.pedir("/orden/\(id)")
                fallos = 0
                let texto = o.mensaje ?? ""
                progreso = max(progreso, o.progreso ?? progreso)
                if o.estado == "listo" {
                    terminar(ok: true, texto: texto.isEmpty ? "¡Listo! \(nombre) quedó hecho." : texto, nombre: nombre)
                    return
                }
                if o.estado == "error" {
                    terminar(ok: false, texto: texto.isEmpty ? "Hubo un problema con \(nombre)." : texto, nombre: nombre)
                    return
                }
                if texto != ultimoMensaje {
                    ultimoMensaje = texto
                    mensaje = texto
                    mostrarEnIsla(estado: "trabajando", texto: texto, progreso: progreso, titulo: nombre)
                }
            } catch {
                fallos += 1
                if fallos >= 15 {
                    terminar(ok: false, texto: "Perdí la conexión con el PC.", nombre: nombre)
                    return
                }
            }
            if Date().timeIntervalSince(inicio) > 45 * 60 {
                terminar(ok: false, texto: "La tarea se demoró demasiado. Revisa el PC.", nombre: nombre)
                return
            }
        }
    }

    private func terminar(ok: Bool, texto: String, nombre: String) {
        progreso = ok ? 1 : progreso
        decir(texto, fase: ok ? .listo : .error)
        mostrarEnIsla(estado: ok ? "listo" : "error", texto: texto, progreso: progreso, titulo: nombre, alerta: true)
        sonidos.mantenerDespierto(false)
        // Después de unos segundos Tito vuelve a quedar tranquilo en la isla.
        Task {
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            if !ocupado {
                mostrarEnIsla(estado: "hola", texto: "Tócame para hablar", progreso: 0, titulo: "Tito")
            }
        }
    }

    // MARK: - Archivos del PC

    func buscarArchivo(_ texto: String) {
        guard let puente = Puente.guardado else {
            decir("Primero conéctame con el PC (toca el engranaje).", fase: .error)
            return
        }
        let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpio.isEmpty else { return }
        archivos = []
        decir("Buscando «\(limpio)» en tu PC…", fase: .buscando)
        Task {
            do {
                let r: RespuestaOrden = try await puente.pedir("/buscar", metodo: "POST", cuerpo: ["texto": limpio])
                for _ in 0..<120 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    let p: PedidoBusqueda = try await puente.pedir("/pedido/\(r.id)")
                    if p.estado == "listo" {
                        archivos = p.resultado ?? []
                        if archivos.isEmpty {
                            decir(p.mensaje?.isEmpty == false ? p.mensaje! : "No encontré archivos con ese nombre.", fase: .saludo)
                        } else {
                            let extra = (p.mensaje ?? "").isEmpty ? "" : " " + (p.mensaje ?? "")
                            decir("Encontré \(archivos.count). Toca el que quieres.\(extra)", fase: .resultados)
                        }
                        return
                    }
                    if p.estado == "error" {
                        decir(p.mensaje ?? "No pude buscar.", fase: .error)
                        return
                    }
                }
                decir("El PC se demoró mucho buscando. Intenta con otro nombre.", fase: .error)
            } catch {
                decir("No pude buscar: \(error.localizedDescription)", fase: .error)
            }
        }
    }

    func traer(_ archivo: ArchivoPC) {
        guard let puente = Puente.guardado, trayendo == nil else { return }
        trayendo = archivo.ruta
        mensaje = "Trayendo «\(archivo.nombre)»…"
        sonidos.mantenerDespierto(true)
        Task {
            defer {
                trayendo = nil
                sonidos.mantenerDespierto(false)
            }
            do {
                let r: RespuestaOrden = try await puente.pedir("/pedir-archivo", metodo: "POST", cuerpo: ["ruta": archivo.ruta])
                var listo = false
                for _ in 0..<180 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    let p: PedidoArchivo = try await puente.pedir("/pedido/\(r.id)")
                    if p.estado == "listo" { listo = true; break }
                    if p.estado == "error" {
                        decir(p.mensaje ?? "No pude traer el archivo.", fase: .resultados)
                        return
                    }
                }
                guard listo else {
                    decir("El PC se demoró mucho enviando el archivo.", fase: .resultados)
                    return
                }
                var datos: Data? = nil
                for _ in 0..<15 {
                    datos = try await puente.descargar(r.id)
                    if datos != nil { break }
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                }
                guard let datos else {
                    decir("El archivo no llegó. Intenta otra vez.", fase: .resultados)
                    return
                }
                let carpeta = FileManager.default.temporaryDirectory.appendingPathComponent("Tito", isDirectory: true)
                try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
                let destino = carpeta.appendingPathComponent(archivo.nombre)
                try? FileManager.default.removeItem(at: destino)
                try datos.write(to: destino)
                decir("¡Aquí está! Puedes verlo o compartirlo.", fase: .resultados)
                archivoAbierto = destino
            } catch {
                decir("No pude traer el archivo: \(error.localizedDescription)", fase: .resultados)
            }
        }
    }

    // MARK: - Isla dinámica

    /// Muestra (o actualiza) a Tito en la isla dinámica.
    func mostrarEnIsla(estado: String = "hola", texto: String = "Tócame para hablar",
                       progreso: Double = 0, titulo: String = "Tito", alerta: Bool = false, renovar: Bool = false) {
        let nombres = Array(tareas.prefix(2).map { $0.nombre })
        let contenido = ActivityContent(
            state: TitoAtributos.ContentState(estado: estado, mensaje: texto, progreso: progreso,
                                              titulo: titulo, tareas: nombres),
            staleDate: nil)
        Task {
            if renovar {
                for vieja in Activity<TitoAtributos>.activities {
                    await vieja.end(nil, dismissalPolicy: .immediate)
                }
                actividad = nil
            }
            if actividad?.activityState != .active {
                actividad = Activity<TitoAtributos>.activities.first { $0.activityState == .active }
            }
            if let a = actividad {
                if alerta {
                    let aviso = AlertConfiguration(title: "Tito", body: "\(texto)", sound: .default)
                    await a.update(contenido, alertConfiguration: aviso)
                } else {
                    await a.update(contenido)
                }
                return
            }
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            actividad = try? Activity.request(attributes: TitoAtributos(titulo: "Tito"), content: contenido, pushType: nil)
        }
    }

    /// Lo llama el botón de una tarea en la isla dinámica (sin abrir la app).
    func ejecutarDesdeIsla(_ nombre: String) async {
        if tareas.isEmpty { await refrescarPC() }
        let tarea = tareas.first { $0.nombre == nombre } ?? TareaPC(nombre: nombre, frases: nil)
        ejecutar(tarea)
        // Da tiempo a que la orden salga hacia el PC antes de que iOS duerma la app.
        try? await Task.sleep(nanoseconds: 4_000_000_000)
    }

    func quitarDeIsla() {
        Task {
            for a in Activity<TitoAtributos>.activities {
                await a.end(nil, dismissalPolicy: .immediate)
            }
            actividad = nil
        }
    }
}
