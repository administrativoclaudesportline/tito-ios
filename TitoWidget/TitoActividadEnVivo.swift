import ActivityKit
import SwiftUI
import WidgetKit

/// Tito en la isla dinámica y en la pantalla bloqueada.
struct TitoActividadEnVivo: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TitoAtributos.self) { context in
            // Pantalla bloqueada / notificación
            HStack(spacing: 14) {
                CaraTito(estado: context.state.estado)
                    .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.attributes.titulo)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                    Text(context.state.mensaje)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    if context.state.estado == "trabajando" {
                        ProgressView(value: context.state.progreso)
                            .tint(TitoColor.menta)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .activityBackgroundTint(Color.black.opacity(0.85))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(URL(string: "tito://escuchar"))
        } dynamicIsland: { context in
            DynamicIsland {
                // Isla expandida (al mantenerla presionada o cuando llega un aviso)
                DynamicIslandExpandedRegion(.leading) {
                    CaraTito(estado: context.state.estado)
                        .frame(width: 64, height: 64)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(etiquetaEstado(context.state.estado))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(TitoColor.de(context.state.estado))
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.titulo)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(context.state.mensaje)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        if context.state.estado == "trabajando" {
                            ProgressView(value: context.state.progreso)
                                .tint(TitoColor.menta)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                CaraTito(estado: context.state.estado)
                    .frame(width: 24, height: 24)
            } compactTrailing: {
                if context.state.estado == "trabajando" {
                    ProgressView(value: context.state.progreso)
                        .progressViewStyle(.circular)
                        .tint(TitoColor.menta)
                        .frame(width: 20, height: 20)
                } else {
                    Image(systemName: icono(context.state.estado))
                        .foregroundStyle(TitoColor.de(context.state.estado))
                }
            } minimal: {
                CaraTito(estado: context.state.estado)
                    .frame(width: 22, height: 22)
            }
            .widgetURL(URL(string: "tito://escuchar"))
            .keylineTint(TitoColor.de(context.state.estado))
        }
    }

    private func icono(_ estado: String) -> String {
        switch estado {
        case "listo", "ok": return "checkmark.circle.fill"
        case "permiso": return "hand.raised.fill"
        case "error": return "exclamationmark.triangle.fill"
        default: return "sparkles"
        }
    }
}
