import SwiftUI

// MARK: - LightState
//
// The target a cue wants a single light (or group) to reach. Stored as plain
// Codable values so SwiftData can persist an array of these inside a Cue.
struct LightState: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    // Stable identity of the target light. For HomeKit this is the accessory's
    // uniqueIdentifier string; for a virtual bulb it's its UUID string.
    var lightID: String
    // A human label kept alongside the id so a saved cue still reads sensibly
    // even if the light is offline / the home isn't loaded yet.
    var lightName: String

    var isOn: Bool = true
    var brightness: Double = 1.0        // 0…1
    var hue: Double = 38                // 0…360
    var saturation: Double = 0.0        // 0…1  (0 = white)
    var supportsColor: Bool = true

    var color: Color {
        Color(hue: hue / 360, saturation: saturation, brightness: 1.0)
    }

    // The colour as it would actually appear at this brightness, for previews.
    var renderedColor: Color {
        Color(hue: hue / 360,
              saturation: saturation,
              brightness: isOn ? max(0.08, brightness) : 0.0)
    }

    /// Linear interpolation toward another state — the heart of cross-fades.
    func blended(toward other: LightState, _ t: Double) -> LightState {
        let k = min(max(t, 0), 1)
        var out = self
        out.brightness = brightness + (other.brightness - brightness) * k
        // Interpolate hue along the shortest arc so warm→cool sweeps don't spin
        // the whole wheel.
        out.hue = Self.lerpHue(hue, other.hue, k)
        out.saturation = saturation + (other.saturation - saturation) * k
        // On/off snaps at the midpoint of the fade.
        out.isOn = k < 0.5 ? isOn : other.isOn
        return out
    }

    static func lerpHue(_ a: Double, _ b: Double, _ t: Double) -> Double {
        var d = b - a
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        var h = a + d * t
        if h < 0 { h += 360 }
        if h >= 360 { h -= 360 }
        return h
    }
}
