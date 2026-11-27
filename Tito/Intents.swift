import AppIntents

/// "Oye Siri, Tito": abre la app y Tito se pone a escuchar.
struct HablarConTito: AppIntent {
    static var title: LocalizedStringResource = "Hablar con Tito"
    static var description = IntentDescription("Abre a Tito listo para escucharte.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        TitoModelo.compartido.pedirEscuchar()
        return .result()
    }
}

/// Vuelve a poner a Tito en la isla dinámica (útil en una automatización de Atajos).
struct MostrarTitoEnIsla: LiveActivityIntent {
    static var title: LocalizedStringResource = "Mostrar Tito en la isla"
    static var description = IntentDescription("Pone a Tito en la isla dinámica por 8 horas más.")

    @MainActor
    func perform() async throws -> some IntentResult {
        TitoModelo.compartido.mostrarEnIsla(renovar: true)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        return .result()
    }
}

struct TitoAtajos: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: HablarConTito(),
                    phrases: ["Hablar con \(.applicationName)",
                              "Oye \(.applicationName)"],
                    shortTitle: "Hablar con Tito",
                    systemImageName: "waveform")
        AppShortcut(intent: MostrarTitoEnIsla(),
                    phrases: ["Mostrar \(.applicationName) en la isla"],
                    shortTitle: "Tito en la isla",
                    systemImageName: "capsule.fill")
    }
}
