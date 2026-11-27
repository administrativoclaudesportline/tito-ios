import SwiftUI

/// Colores de Tito según lo que está pasando.
enum TitoColor {
    static let menta = Color(red: 0.37, green: 0.95, blue: 0.86)
    static let verde = Color(red: 0.24, green: 0.86, blue: 0.52)
    static let amarillo = Color(red: 1.0, green: 0.77, blue: 0.24)
    static let rojo = Color(red: 1.0, green: 0.35, blue: 0.37)

    static func de(_ estado: String) -> Color {
        switch estado {
        case "listo", "ok": return verde
        case "permiso", "confirmar": return amarillo
        case "error": return rojo
        default: return menta
        }
    }
}

func etiquetaEstado(_ estado: String) -> String {
    switch estado {
    case "trabajando": return "Trabajando…"
    case "listo", "ok": return "¡Listo!"
    case "permiso": return "Te necesito"
    case "error": return "Problema"
    default: return "Hola"
    }
}

/// La carita de Tito: cubito blanco con pantalla oscura, ojitos y boquita.
/// Se usa en la app y en la isla dinámica.
struct CaraTito: View {
    var estado: String
    var parpadeo: Bool = false
    var hablando: Bool = false
    var mirar: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            let color = TitoColor.de(estado)
            ZStack {
                // cuerpo
                RoundedRectangle(cornerRadius: s * 0.3, style: .continuous)
                    .fill(LinearGradient(colors: [.white, Color(white: 0.88)], startPoint: .top, endPoint: .bottom))
                    .overlay(
                        RoundedRectangle(cornerRadius: s * 0.3, style: .continuous)
                            .stroke(Color(white: 0.75), lineWidth: max(0.5, s * 0.015))
                    )
                // pantalla
                RoundedRectangle(cornerRadius: s * 0.2, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.05, green: 0.09, blue: 0.13),
                                                  Color(red: 0.08, green: 0.16, blue: 0.22)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: s * 0.78, height: s * 0.56)
                    .offset(y: -s * 0.04)
                // ojos y boca
                Group {
                    HStack(spacing: s * 0.18) {
                        Ojo(estado: estado, parpadeo: parpadeo, s: s, color: color)
                        Ojo(estado: estado, parpadeo: parpadeo, s: s, color: color)
                    }
                    .offset(x: mirar.width * s * 0.05, y: -s * 0.1 + mirar.height * s * 0.03)
                    Boca(estado: estado, hablando: hablando, s: s, color: color)
                        .offset(x: mirar.width * s * 0.03, y: s * 0.08 + mirar.height * s * 0.02)
                }
                .shadow(color: color.opacity(0.8), radius: s * 0.04)
                // cachetes
                HStack(spacing: s * 0.42) {
                    Capsule().fill(Color.pink.opacity(0.45)).frame(width: s * 0.11, height: s * 0.05)
                    Capsule().fill(Color.pink.opacity(0.45)).frame(width: s * 0.11, height: s * 0.05)
                }
                .offset(y: s * 0.03)
            }
            .frame(width: s, height: s)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }
}

private struct Ojo: View {
    var estado: String
    var parpadeo: Bool
    var s: CGFloat
    var color: Color

    var body: some View {
        Group {
            if parpadeo {
                Capsule().fill(color).frame(width: s * 0.12, height: s * 0.03)
            } else if estado == "listo" || estado == "ok" {
                ArcoFeliz().stroke(color, style: StrokeStyle(lineWidth: s * 0.04, lineCap: .round))
                    .frame(width: s * 0.13, height: s * 0.08)
            } else if estado == "error" {
                ZStack {
                    Capsule().fill(color).frame(width: s * 0.14, height: s * 0.035).rotationEffect(.degrees(45))
                    Capsule().fill(color).frame(width: s * 0.14, height: s * 0.035).rotationEffect(.degrees(-45))
                }
            } else if estado == "permiso" || estado == "confirmar" {
                Circle().fill(color).frame(width: s * 0.14, height: s * 0.14)
            } else if estado == "trabajando" {
                Circle().trim(from: 0, to: 0.7).stroke(color, style: StrokeStyle(lineWidth: s * 0.035, lineCap: .round))
                    .frame(width: s * 0.13, height: s * 0.13)
            } else {
                Capsule().fill(color).frame(width: s * 0.09, height: s * 0.16)
            }
        }
        .frame(width: s * 0.15, height: s * 0.17)
    }
}

private struct Boca: View {
    var estado: String
    var hablando: Bool
    var s: CGFloat
    var color: Color

    var body: some View {
        Group {
            if hablando {
                Ellipse().fill(color).frame(width: s * 0.09, height: s * 0.07)
            } else if estado == "error" {
                ArcoFeliz().stroke(color, style: StrokeStyle(lineWidth: s * 0.03, lineCap: .round))
                    .rotationEffect(.degrees(180)).frame(width: s * 0.1, height: s * 0.05)
            } else if estado == "permiso" || estado == "confirmar" {
                Circle().fill(color).frame(width: s * 0.05, height: s * 0.05)
            } else {
                MediaLuna().fill(color).frame(width: s * 0.1, height: s * 0.05)
            }
        }
    }
}

/// Arco "^" para los ojitos felices.
struct ArcoFeliz: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.6))
        return p
    }
}

/// Sonrisa (media luna).
struct MediaLuna: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY * 1.9))
        p.closeSubpath()
        return p
    }
}
