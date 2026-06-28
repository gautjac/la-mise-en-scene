import SwiftUI
import Combine

// MARK: - StageLight
//
// One controllable light on the board, regardless of whether it's a real
// HomeKit/Matter bulb or a virtual bulb in the simulator. The rest of the app
// only ever talks to this — the HomeKit details live behind it.
@MainActor
final class StageLight: ObservableObject, Identifiable {
    let id: String                 // accessory uniqueIdentifier, or virtual UUID
    let name: String
    let room: String
    let supportsColor: Bool
    let supportsColorTemp: Bool
    let isVirtual: Bool
    /// Whether the light is reachable right now (HomeKit bridges go offline).
    @Published var isReachable: Bool = true

    // Live, displayed state — drives the on-screen stage visualisation.
    @Published var isOn: Bool = false
    @Published var brightness: Double = 1.0
    @Published var hue: Double = 38
    @Published var saturation: Double = 0.0

    // The actual writer. Virtual lights write to nothing; HomeKit lights write
    // characteristics. Injected so StageLight stays free of HomeKit imports.
    private let writer: LightWriter?

    init(id: String, name: String, room: String,
         supportsColor: Bool, supportsColorTemp: Bool,
         isVirtual: Bool, writer: LightWriter?) {
        self.id = id
        self.name = name
        self.room = room
        self.supportsColor = supportsColor
        self.supportsColorTemp = supportsColorTemp
        self.isVirtual = isVirtual
        self.writer = writer
    }

    var displayColor: Color {
        Color(hue: hue / 360,
              saturation: saturation,
              brightness: isOn ? max(0.06, brightness) : 0.0)
    }

    /// A LightState snapshot of the light right now — used when capturing the
    /// current look into a new cue.
    var snapshot: LightState {
        LightState(lightID: id, lightName: name,
                   isOn: isOn, brightness: brightness,
                   hue: hue, saturation: saturation,
                   supportsColor: supportsColor)
    }

    /// Apply a target state to this light (updates the display and, for real
    /// lights, writes the HomeKit characteristics).
    func apply(_ s: LightState) {
        isOn = s.isOn
        brightness = s.brightness
        if supportsColor {
            hue = s.hue
            saturation = s.saturation
        }
        Task { await writer?.write(state: s, to: id) }
    }

    /// Update only the live display values (used while a cross-fade animates so
    /// we don't spam the bridge with a write per frame).
    func setDisplay(isOn: Bool, brightness: Double, hue: Double, saturation: Double) {
        self.isOn = isOn
        self.brightness = brightness
        if supportsColor {
            self.hue = hue
            self.saturation = saturation
        }
    }

    /// Push the current live display values out to the hardware once.
    func commitDisplay() {
        Task { await writer?.write(state: snapshot, to: id) }
    }
}

// MARK: - LightWriter
//
// The seam between StageLight and the actual hardware. HomeKit provides a
// concrete implementation; virtual lights pass nil.
protocol LightWriter: Sendable {
    func write(state: LightState, to lightID: String) async
}
