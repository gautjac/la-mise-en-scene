import SwiftData
import SwiftUI

// MARK: - Cue
//
// A named lighting look: a set of target LightStates plus a representative
// accent colour used on its board card. Tap a cue to apply it instantly.
@Model
final class Cue {
    var id: UUID = UUID()
    var name: String = "Nouveau cue"
    var symbol: String = "theatermasks.fill"      // SF Symbol on the card
    var accentHex: String = "#E0A24A"             // card gel tint
    var sortIndex: Int = 0
    var isTemplate: Bool = false
    var createdAt: Date = Date()

    // The per-light targets, stored as JSON so SwiftData persists the value array.
    var statesData: Data = Data()

    init(name: String,
         symbol: String = "theatermasks.fill",
         accentHex: String = "#E0A24A",
         states: [LightState] = [],
         isTemplate: Bool = false,
         sortIndex: Int = 0) {
        self.name = name
        self.symbol = symbol
        self.accentHex = accentHex
        self.isTemplate = isTemplate
        self.sortIndex = sortIndex
        self.states = states
    }

    var states: [LightState] {
        get { (try? JSONDecoder().decode([LightState].self, from: statesData)) ?? [] }
        set { statesData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    var accent: Color { Color(hex: accentHex) ?? Stage.brass }

    // Average rendered colour, for a glow behind the card.
    var summaryColor: Color {
        let on = states.filter { $0.isOn }
        guard let first = on.first else { return .black }
        var h = first.hue, s = first.saturation, b = first.brightness
        for st in on.dropFirst() {
            h = LightState.lerpHue(h, st.hue, 0.5)
            s = (s + st.saturation) / 2
            b = (b + st.brightness) / 2
        }
        return Color(hue: h / 360, saturation: s, brightness: max(0.12, b))
    }
}

// MARK: - Spectacle
//
// An ordered chain of cues with timing — a lighting show. Each step holds a
// cue id, how long to hold it, and the cross-fade time into it.
@Model
final class Spectacle {
    var id: UUID = UUID()
    var name: String = "Nouveau spectacle"
    var createdAt: Date = Date()
    var loops: Bool = false
    var sortIndex: Int = 0
    // Steps stored as JSON value array (cue id + timings).
    var stepsData: Data = Data()

    init(name: String, steps: [SpectacleStep] = [], loops: Bool = false, sortIndex: Int = 0) {
        self.name = name
        self.loops = loops
        self.sortIndex = sortIndex
        self.steps = steps
    }

    var steps: [SpectacleStep] {
        get { (try? JSONDecoder().decode([SpectacleStep].self, from: stepsData)) ?? [] }
        set { stepsData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    var totalDuration: Double {
        steps.reduce(0) { $0 + $1.crossfade + $1.hold }
    }
}

struct SpectacleStep: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var cueID: UUID
    var cueName: String          // denormalised label for the timeline
    var crossfade: Double = 1.5  // seconds to fade into this cue
    var hold: Double = 3.0       // seconds to hold once reached
}

// MARK: - Color <-> hex helpers
extension Color {
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255)
    }
}
