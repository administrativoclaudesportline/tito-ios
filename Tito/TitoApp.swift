import SwiftUI

@main
struct TitoApp: App {
    @StateObject private var tito = TitoModelo.compartido

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(tito)
                .preferredColorScheme(.dark)
                .onOpenURL { tito.abrir(url: $0) }
        }
    }
}
