import ActivityKit
import SwiftUI
import UIKit

/// Guarda el identificador de la tarea en segundo plano.
final class TareaFondo {
    var id: UIBackgroundTaskIdentifier = .invalid
}

@MainActor
struct ContentView: View {
    @State private var actividad: Activity<TitoAtributos>?
    @State private var estado = "hola"
    @State private var mensaje = "¡Hola Rafa! ¿Qué hacemos?"
    @State private var hablando = false
    @State private var probando = false
    @State private var aviso = ""

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.02, green: 0.03, blue: 0.06), Color(red: 0.05, green: 0.09, blue: 0.14)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer(minLength: 10)

                // Tito grande, parpadeando y flotando
                TimelineView(.animation) { linea in
                    let t = linea.date.timeIntervalSinceReferenceDate
                    let parpadeo = t.truncatingRemainder(dividingBy: 4.5) < 0.13 && estado == "hola"
                    CaraTito(estado: estado,
                             parpadeo: parpadeo,
                             hablando: hablando && Int(t * 8) % 2 == 0,
                             mirar: CGSize(width: sin(t * 0.7) * 0.6, height: cos(t * 0.5) * 0.4))
                        .frame(width: 170, height: 170)
                        .offset(y: sin(t * 1.8) * 6)
                        .shadow(color: TitoColor.de(estado).opacity(0.25), radius: 30)
                }
                .frame(height: 200)

                // Burbuja
                VStack(alignment: .leading, spacing: 8) {
                    Text("Tito")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.6))
                    Text(mensaje)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(22)
                .background(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .fill(Color.black)
                        .overlay(
                            RoundedRectangle(cornerRadius: 30, style: .continuous)
                                .stroke(LinearGradient(colors: [.white.opacity(0.08), .white.opacity(0.45)],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.6), radius: 20, y: 10)
                )
                .padding(.horizontal, 22)

                VStack(spacing: 12) {
                    Button(action: probarIsla) {
                        Label(probando ? "Probando…" : "Probar la isla dinámica", systemImage: "sparkles")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Capsule().fill(Color.white))
                            .foregroundStyle(.black)
                    }
                    .disabled(probando)

                    Button(action: terminar) {
                        Text("Quitar a Tito de la isla")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(Color(white: 0.17)))
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 22)

                if !aviso.isEmpty {
                    Text(aviso)
                        .font(.footnote)
                        .foregroundStyle(TitoColor.amarillo)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                }
                Spacer()
            }
        }
    }

    // MARK: - Isla dinámica

    /// Simula una tarea: Tito sale en la isla, muestra el avance y avisa que terminó.
    private func probarIsla() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            aviso = "Activa las Actividades en vivo: Ajustes → Tito → Actividades en vivo."
            return
        }
        aviso = "Bloquea el iPhone o sal de la app para ver a Tito en la isla."
        probando = true
        estado = "trabajando"
        mensaje = "Actualizando el PBI de Conciliación Bancaria…"
        hablar()

        let atributos = TitoAtributos(titulo: "PBI Conciliación Bancaria")
        let inicial = TitoAtributos.ContentState(estado: "trabajando", mensaje: "Abriendo Power BI…", progreso: 0.05)
        do {
            actividad = try Activity.request(attributes: atributos,
                                             content: ActivityContent(state: inicial, staleDate: nil),
                                             pushType: nil)
        } catch {
            aviso = "No pude mostrar la isla: \(error.localizedDescription)"
            probando = false
            return
        }

        // Pide unos segundos extra para seguir actualizando aunque salgas de la app
        let tarea = TareaFondo()
        tarea.id = UIApplication.shared.beginBackgroundTask {
            UIApplication.shared.endBackgroundTask(tarea.id)
        }

        Task {
            let pasos: [(String, Double)] = [("Actualizando los datos…", 0.3),
                                             ("Guardando…", 0.6),
                                             ("Publicando en Ventas Universal Street…", 0.85)]
            for (texto, avance) in pasos {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                await actualizar(estado: "trabajando", mensaje: texto, progreso: avance)
            }
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            await actualizar(estado: "listo", mensaje: "¡Listo! El PBI quedó actualizado.", progreso: 1)
            await MainActor.run {
                estado = "listo"
                mensaje = "¡Listo! El PBI quedó actualizado."
                probando = false
                hablar()
            }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            await finalizar()
            await MainActor.run {
                estado = "hola"
                mensaje = "¡Hola Rafa! ¿Qué hacemos?"
            }
            UIApplication.shared.endBackgroundTask(tarea.id)
        }
    }

    private func actualizar(estado: String, mensaje: String, progreso: Double) async {
        let contenido = TitoAtributos.ContentState(estado: estado, mensaje: mensaje, progreso: progreso)
        await actividad?.update(ActivityContent(state: contenido, staleDate: nil))
        await MainActor.run { self.mensaje = mensaje }
    }

    private func finalizar() async {
        guard let actividad else { return }
        let ultimo = TitoAtributos.ContentState(estado: "listo", mensaje: "¡Listo!", progreso: 1)
        await actividad.end(ActivityContent(state: ultimo, staleDate: nil), dismissalPolicy: .immediate)
        await MainActor.run { self.actividad = nil }
    }

    private func terminar() {
        Task {
            for a in Activity<TitoAtributos>.activities {
                await a.end(nil, dismissalPolicy: .immediate)
            }
            await MainActor.run {
                actividad = nil
                probando = false
                estado = "hola"
                mensaje = "¡Hola Rafa! ¿Qué hacemos?"
                aviso = ""
            }
        }
    }

    private func hablar() {
        hablando = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { hablando = false }
    }
}
