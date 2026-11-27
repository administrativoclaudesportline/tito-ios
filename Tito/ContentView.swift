import QuickLook
import SwiftUI

struct ContentView: View {
    @EnvironmentObject var tito: TitoModelo
    @Environment(\.scenePhase) private var escena

    @State private var islaGrande = false
    @State private var fuera = false
    @State private var burbuja = false
    @State private var ajustes = false

    var body: some View {
        GeometryReader { geo in
            // Las coordenadas empiezan debajo de la zona segura: la isla queda "arriba" (y negativa).
            let arriba = geo.safeAreaInsets.top
            let islaY = -arriba * 0.5
            let titoY = geo.size.height * 0.06

            ZStack(alignment: .top) {
                LinearGradient(colors: [Color(red: 0.02, green: 0.03, blue: 0.06),
                                        Color(red: 0.05, green: 0.09, blue: 0.14)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()

                // Tito sale de la isla dinámica
                TimelineView(.animation) { linea in
                    let t = linea.date.timeIntervalSinceReferenceDate
                    let parpadeo = t.truncatingRemainder(dividingBy: 4.5) < 0.13 && tito.fase == .saludo
                    CaraTito(estado: estadoCara,
                             parpadeo: parpadeo,
                             hablando: tito.hablando && Int(t * 8) % 2 == 0,
                             mirar: CGSize(width: sin(t * 0.7) * 0.6, height: cos(t * 0.5) * 0.4))
                        .frame(width: 150, height: 150)
                        .shadow(color: TitoColor.de(estadoCara).opacity(0.3), radius: 30)
                        .offset(y: fuera ? sin(t * 1.8) * 5 : 0)
                }
                .scaleEffect(fuera ? 1 : 0.16)
                .position(x: geo.size.width / 2, y: fuera ? titoY + 75 : islaY + 8)
                .opacity(fuera ? 1 : 0.0)

                // La "isla" que se estira para dejar salir a Tito
                Capsule()
                    .fill(Color.black)
                    .frame(width: islaGrande ? 210 : 126, height: islaGrande ? 58 : 37)
                    .position(x: geo.size.width / 2, y: islaY + (islaGrande ? 10 : 0))
                    .allowsHitTesting(false)

                VStack(spacing: 18) {
                    Spacer().frame(height: titoY + 160)

                    if burbuja {
                        Burbuja(texto: tito.mensaje, oido: tito.fase == .escuchando ? tito.oido : "")
                            .transition(.scale(scale: 0.85, anchor: .top).combined(with: .opacity))
                    }

                    acciones
                        .opacity(burbuja ? 1 : 0)

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)

                HStack {
                    EstadoConexion(conectado: tito.pcConectado, configurado: tito.configurado)
                    Spacer()
                    Button { ajustes = true } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.55))
                            .padding(10)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .opacity(burbuja ? 1 : 0)
            }
        }
        .sheet(isPresented: $ajustes) { Ajustes().environmentObject(tito) }
        .quickLookPreview($tito.archivoAbierto)
        .onAppear(perform: salirDeLaIsla)
        .onChange(of: escena) { _, nueva in
            if nueva == .active {
                Task { await tito.refrescarPC() }
                if tito.pidioEscuchar && burbuja { tito.escuchar() }
            }
        }
        .onChange(of: tito.pidioEscuchar) { _, pide in
            if pide && burbuja { tito.escuchar() }
        }
    }

    private var estadoCara: String {
        switch tito.fase {
        case .saludo, .escuchando: return "hola"
        case .confirmar: return "confirmar"
        case .trabajando: return "trabajando"
        case .listo, .resultados: return "listo"
        case .error: return "error"
        case .buscando: return "trabajando"
        }
    }

    private func salirDeLaIsla() {
        guard !fuera else { return }
        withAnimation(.easeOut(duration: 0.22)) { islaGrande = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            withAnimation(.spring(response: 0.55, dampingFraction: 0.62)) { fuera = true }
            try? await Task.sleep(nanoseconds: 240_000_000)
            withAnimation(.easeInOut(duration: 0.3)) { islaGrande = false }
            try? await Task.sleep(nanoseconds: 130_000_000)
            withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) { burbuja = true }
            if !tito.ocupado { tito.mostrarEnIsla() }
            await tito.refrescarPC()
            if tito.fase == .saludo {
                if tito.configurado {
                    // Saluda y se queda escuchando, como cuando lo llamas en el PC.
                    tito.decir("¡Hola Rafa! ¿Qué hacemos?")
                    try? await Task.sleep(nanoseconds: 1_300_000_000)
                    if tito.fase == .saludo { tito.escuchar() }
                } else {
                    tito.decir("¡Hola Rafa! Primero conéctame con tu PC (toca el engranaje).")
                }
            } else if tito.pidioEscuchar {
                tito.escuchar()
            }
        }
    }

    // MARK: - Botones según lo que esté pasando

    @ViewBuilder private var acciones: some View {
        switch tito.fase {
        case .escuchando:
            BotonGrande(texto: "Listo", icono: "checkmark", claro: true) { tito.dejarDeEscuchar() }
            OndasVoz()
        case .confirmar(let tarea):
            BotonGrande(texto: "Sí, hazlo", icono: "bolt.fill", claro: true) { tito.ejecutar(tarea) }
            BotonGrande(texto: "No, otra cosa", icono: "xmark", claro: false) {
                tito.decir("Ok. ¿Qué hacemos entonces?", fase: .saludo)
            }
        case .trabajando:
            VStack(alignment: .leading, spacing: 10) {
                Text(tito.tareaActual)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
                ProgressView(value: tito.progreso)
                    .tint(TitoColor.menta)
                Text("Puedes bloquear el celular: te aviso en la isla cuando termine.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.45))
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 22).fill(Color.white.opacity(0.07)))
        case .buscando:
            HStack(spacing: 12) {
                ProgressView().tint(TitoColor.menta)
                Text("Buscando en la Z: y en tu PC…")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
            }
        case .resultados:
            ListaArchivos()
            HStack(spacing: 10) {
                BotonGrande(texto: "Hablar", icono: "mic.fill", claro: true) { tito.escuchar() }
                BotonGrande(texto: "Listo", icono: "checkmark", claro: false) {
                    tito.archivos = []
                    tito.decir("¿Qué más hacemos?", fase: .saludo)
                }
            }
        default:
            BotonGrande(texto: "Hablar con Tito", icono: "mic.fill", claro: true) { tito.escuchar() }
            BuscadorArchivo()
            ListaTareas()
        }
    }
}

// MARK: - Piezas

struct Burbuja: View {
    var texto: String
    var oido: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tito")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.55))
            Text(texto)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            if !oido.isEmpty {
                Text("“\(oido)”")
                    .font(.body)
                    .foregroundStyle(TitoColor.menta)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color.black)
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(LinearGradient(colors: [.white.opacity(0.06), .white.opacity(0.4)],
                                               startPoint: .top, endPoint: .bottom), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.6), radius: 20, y: 10)
        )
        .animation(.easeOut(duration: 0.2), value: texto)
    }
}

struct BotonGrande: View {
    var texto: String
    var icono: String
    var claro: Bool
    var accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Label(texto, systemImage: icono)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Capsule().fill(claro ? Color.white : Color(white: 0.17)))
                .foregroundStyle(claro ? Color.black : Color.white)
        }
    }
}

struct OndasVoz: View {
    var body: some View {
        TimelineView(.animation) { linea in
            let t = linea.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<9, id: \.self) { i in
                    Capsule()
                        .fill(TitoColor.menta)
                        .frame(width: 5, height: 8 + 22 * abs(sin(t * 5 + Double(i) * 0.7)))
                }
            }
            .frame(height: 34)
        }
    }
}

struct ListaTareas: View {
    @EnvironmentObject var tito: TitoModelo

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !tito.tareas.isEmpty {
                Text("O toca una tarea")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.5))
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(tito.tareas) { t in
                            Button { tito.decir("¿Hago «\(t.nombre)»?", fase: .confirmar(t)) } label: {
                                HStack {
                                    Image(systemName: "bolt.horizontal.fill")
                                        .foregroundStyle(TitoColor.menta)
                                    Text(t.nombre)
                                        .foregroundStyle(.white)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                }
                                .padding(14)
                                .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.07)))
                            }
                        }
                    }
                }
                .frame(maxHeight: 260)
            }
        }
        .padding(.top, 6)
    }
}

struct EstadoConexion: View {
    var conectado: Bool?
    var configurado: Bool

    var body: some View {
        let (texto, color): (String, Color) = {
            if !configurado { return ("Sin conectar", TitoColor.amarillo) }
            switch conectado {
            case .some(true): return ("PC conectado", TitoColor.verde)
            case .some(false): return ("PC desconectado", TitoColor.rojo)
            case .none: return ("Buscando PC…", .gray)
            }
        }()
        return HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(texto).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.7))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color.white.opacity(0.08)))
    }
}

struct Ajustes: View {
    @EnvironmentObject var tito: TitoModelo
    @Environment(\.dismiss) private var cerrar
    @State private var url = UserDefaults.standard.string(forKey: Puente.claveURL) ?? ""
    @State private var token = UserDefaults.standard.string(forKey: Puente.claveToken) ?? ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Conexión con el PC") {
                    TextField("Dirección del puente", text: $url)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    SecureField("Clave", text: $token)
                }
                Section {
                    Button("Guardar y probar") {
                        Puente.guardar(url: url, token: token)
                        tito.configurado = !url.isEmpty && !token.isEmpty
                        Task { await tito.refrescarPC() }
                        cerrar()
                    }
                }
                Section("Isla dinámica") {
                    Button("Mostrar a Tito en la isla") { tito.mostrarEnIsla(renovar: true) }
                    Button("Quitar a Tito de la isla", role: .destructive) { tito.quitarDeIsla() }
                }
                Section {
                    Text("Di «Oye Siri, Tito» para llamarlo, o tócalo en la isla dinámica.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Ajustes")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Cerrar") { cerrar() } } }
        }
    }
}

struct BuscadorArchivo: View {
    @EnvironmentObject var tito: TitoModelo
    @State private var texto = ""

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.white.opacity(0.5))
            TextField("Buscar un archivo en el PC", text: $texto)
                .foregroundStyle(.white)
                .submitLabel(.search)
                .onSubmit {
                    tito.buscarArchivo(texto)
                    texto = ""
                }
        }
        .padding(14)
        .background(Capsule().fill(Color.white.opacity(0.08)))
    }
}

struct ListaArchivos: View {
    @EnvironmentObject var tito: TitoModelo

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(tito.archivos) { a in
                    Button { tito.traer(a) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: a.icono)
                                .font(.title3)
                                .foregroundStyle(TitoColor.menta)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(a.nombre)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text(a.carpeta)
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.45))
                                    .lineLimit(1)
                                    .truncationMode(.head)
                                Text("\(a.tamanoTexto) · \(a.fecha)")
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                            Spacer()
                            if tito.trayendo == a.ruta {
                                ProgressView().tint(TitoColor.menta)
                            } else {
                                Image(systemName: "arrow.down.circle")
                                    .foregroundStyle(.white.opacity(0.5))
                            }
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.07)))
                    }
                    .disabled(tito.trayendo != nil)
                }
            }
        }
        .frame(maxHeight: 340)
    }
}
