import SwiftUI

// MARK: - Cue templates
//
// Built-in looks the user can drop onto the board for any set of lights. Each
// template knows how to paint itself across whatever lights are present, so it
// works equally on a virtual board and a real home.
enum CueTemplates {

    struct Template: Identifiable {
        let id = UUID()
        let name: String
        let symbol: String
        let accentHex: String
        let blurb: String
        // (isOn, brightness, hue, saturation) given a light's index & count.
        let paint: (Int, Int) -> (Bool, Double, Double, Double)
    }

    static let all: [Template] = [
        Template(name: "Souper", symbol: "fork.knife", accentHex: "#E0913C",
                 blurb: "Ambre tamisé, chaleur de table.") { _, _ in
            (true, 0.45, 32, 0.55)
        },
        Template(name: "Cinéma", symbol: "film.fill", accentHex: "#3B5B8C",
                 blurb: "Pénombre bleutée, écran roi.") { i, _ in
            (true, i == 0 ? 0.10 : 0.18, 222, 0.55)
        },
        Template(name: "Aube", symbol: "sunrise.fill", accentHex: "#E8B25A",
                 blurb: "Lever de soleil doux, réveil lent.") { i, n in
            let warmth = 18 + Double(i) / Double(max(1, n - 1)) * 24
            return (true, 0.30 + Double(i) * 0.05, warmth, 0.40)
        },
        Template(name: "Fête", symbol: "party.popper.fill", accentHex: "#C84BB0",
                 blurb: "Gels saturés en rotation, ça pulse.") { i, _ in
            let hues = [312.0, 268, 190, 8, 150]
            return (true, 0.95, hues[i % hues.count], 0.85)
        },
        Template(name: "Concentration", symbol: "brain.head.profile", accentHex: "#5FA8B5",
                 blurb: "Blanc froid, net et stable.") { _, _ in
            (true, 0.85, 205, 0.10)
        },
        Template(name: "Velours", symbol: "theatermasks.fill", accentHex: "#8C2B45",
                 blurb: "Rouge théâtre, rideau fermé.") { _, _ in
            (true, 0.40, 348, 0.78)
        },
        Template(name: "Noir", symbol: "moon.stars.fill", accentHex: "#2A2A33",
                 blurb: "Black-out complet.") { _, _ in
            (false, 0.0, 0, 0)
        }
    ]

    /// Materialise a template into a real Cue for the given lights.
    static func makeCue(_ t: Template, lights: [StageLight]) -> Cue {
        let n = lights.count
        let states = lights.enumerated().map { (i, l) -> LightState in
            let (on, b, h, s) = t.paint(i, n)
            return LightState(lightID: l.id, lightName: l.name,
                              isOn: on, brightness: b,
                              hue: h, saturation: l.supportsColor ? s : 0,
                              supportsColor: l.supportsColor)
        }
        return Cue(name: t.name, symbol: t.symbol, accentHex: t.accentHex,
                   states: states, isTemplate: true)
    }
}
