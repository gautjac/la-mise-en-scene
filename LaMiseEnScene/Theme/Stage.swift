import SwiftUI

// MARK: - The stage palette
//
// A lighting desk lives in the dark so the gels read true. Everything here is
// black desk, brushed metal, velvet-stage glow, and saturated gel swatches —
// the colours a lighting designer actually reaches for.
enum Stage {
    // Desk & curtain
    static let deskBlack = Color(red: 0.06, green: 0.06, blue: 0.075)
    static let deskPanel = Color(red: 0.10, green: 0.10, blue: 0.125)
    static let deskRaised = Color(red: 0.145, green: 0.145, blue: 0.17)
    static let velvet = Color(red: 0.14, green: 0.04, blue: 0.07)      // back curtain
    static let velvetGlow = Color(red: 0.30, green: 0.08, blue: 0.13)
    static let brass = Color(red: 0.83, green: 0.69, blue: 0.42)        // fader caps, accents
    static let brassDim = Color(red: 0.55, green: 0.45, blue: 0.28)
    static let chalk = Color(red: 0.92, green: 0.90, blue: 0.86)        // labels
    static let chalkDim = Color(red: 0.60, green: 0.59, blue: 0.56)
    static let groove = Color(red: 0.04, green: 0.04, blue: 0.05)       // fader track

    // The classic gel swatch row — warm to cool, the language of stage colour.
    static let gels: [GelSwatch] = [
        GelSwatch(name: "Ambre",      hue: 28,  sat: 0.78),
        GelSwatch(name: "Paille",     hue: 45,  sat: 0.62),
        GelSwatch(name: "Rose",       hue: 340, sat: 0.55),
        GelSwatch(name: "Magenta",    hue: 312, sat: 0.78),
        GelSwatch(name: "Lavande",    hue: 268, sat: 0.52),
        GelSwatch(name: "Indigo",     hue: 232, sat: 0.74),
        GelSwatch(name: "Cyan",       hue: 190, sat: 0.70),
        GelSwatch(name: "Menthe",     hue: 150, sat: 0.55),
        GelSwatch(name: "Vert",       hue: 120, sat: 0.66),
        GelSwatch(name: "Feu",        hue: 8,   sat: 0.82),
        GelSwatch(name: "Blanc chaud", hue: 38, sat: 0.18),
        GelSwatch(name: "Blanc froid", hue: 210, sat: 0.14)
    ]

    // The velvet-stage background used on most screens.
    static var backdrop: some View {
        ZStack {
            deskBlack
            RadialGradient(
                colors: [velvetGlow.opacity(0.55), velvet.opacity(0.25), .clear],
                center: .top, startRadius: 20, endRadius: 620
            )
            LinearGradient(
                colors: [.clear, deskBlack.opacity(0.9)],
                startPoint: .center, endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }
}

struct GelSwatch: Identifiable, Hashable {
    let name: String
    let hue: Double          // 0–360
    let sat: Double          // 0–1
    var id: String { name }

    var color: Color {
        Color(hue: hue / 360, saturation: sat, brightness: 1.0)
    }
}

// MARK: - Stage typography
extension Font {
    static func stageTitle(_ size: CGFloat = 30) -> Font {
        .system(size: size, weight: .bold, design: .serif)
    }
    static func stageLabel(_ size: CGFloat = 13) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }
    static func deskMono(_ size: CGFloat = 13) -> Font {
        .system(size: size, weight: .medium, design: .monospaced)
    }
}

// MARK: - Reusable desk surfaces
struct DeskPanel<Content: View>: View {
    var content: () -> Content
    init(@ViewBuilder content: @escaping () -> Content) { self.content = content }
    var body: some View {
        content()
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Stage.deskPanel)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.06), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.5), radius: 14, y: 8)
            )
    }
}

// A small engraved brass-style caption used for section headers.
struct GravureLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .tracking(2.5)
            .foregroundStyle(Stage.brass)
    }
}
