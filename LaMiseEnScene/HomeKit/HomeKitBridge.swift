import Foundation
import HomeKit
import Combine

// MARK: - HomeKitBridge
//
// Reads the home (homes → rooms → lightbulb accessories) through HMHomeManager
// and writes power / brightness / hue / saturation / colour-temperature
// characteristics. Matter bulbs surface through HomeKit, so they appear here
// too.
//
// Everything is guarded: the manager may report no homes, the user may deny
// permission, accessories may be unreachable. None of that is allowed to crash
// — the app simply shows the simulated board instead.
@MainActor
final class HomeKitBridge: NSObject, ObservableObject, LightWriter {

    enum Availability: Equatable {
        case unknown          // still waiting for HMHomeManager to settle
        case noHomes          // permission fine, but no home / no light accessories
        case ready            // at least one light accessory found
        case denied           // user said no, or HomeKit unavailable
    }

    @Published private(set) var availability: Availability = .unknown
    /// Discovered light accessories, mapped to the app's StageLight type.
    @Published private(set) var lights: [StageLight] = []
    @Published private(set) var homeName: String = ""

    private let manager = HMHomeManager()
    // Keep concrete HMCharacteristic references keyed by light id so writes are
    // O(1) and we never re-walk the accessory graph on the hot path.
    private var powerChars: [String: HMCharacteristic] = [:]
    private var brightnessChars: [String: HMCharacteristic] = [:]
    private var hueChars: [String: HMCharacteristic] = [:]
    private var saturationChars: [String: HMCharacteristic] = [:]
    private var colorTempChars: [String: HMCharacteristic] = [:]

    override init() {
        super.init()
        manager.delegate = self
        // If HomeKit never calls back (Simulator with no entitlement), settle to
        // noHomes after a beat so the UI can move on to the simulated board.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            guard let self else { return }
            if self.availability == .unknown { self.refresh() }
        }
    }

    var authStatus: HMHomeManagerAuthorizationStatus { manager.authorizationStatus }

    // MARK: Discovery
    func refresh() {
        // authorizedRestricted / not determined are handled gracefully: an empty
        // homes array simply yields .noHomes.
        if manager.authorizationStatus.contains(.restricted) {
            availability = .denied
            lights = []
            return
        }

        var found: [StageLight] = []
        powerChars.removeAll(); brightnessChars.removeAll()
        hueChars.removeAll(); saturationChars.removeAll(); colorTempChars.removeAll()

        let home = manager.homes.first
        homeName = home?.name ?? ""

        if let home {
            // Map accessory → room name for nice grouping.
            var roomOf: [UUID: String] = [:]
            for room in home.rooms {
                for acc in room.accessories { roomOf[acc.uniqueIdentifier] = room.name }
            }
            for acc in home.accessories {
                acc.delegate = self
                guard let lb = lightbulbService(in: acc) else { continue }
                let id = acc.uniqueIdentifier.uuidString
                let roomName = roomOf[acc.uniqueIdentifier] ?? home.roomForEntireHome().name

                var hasColor = false, hasTemp = false
                for c in lb.characteristics {
                    switch c.characteristicType {
                    case HMCharacteristicTypePowerState:       powerChars[id] = c
                    case HMCharacteristicTypeBrightness:       brightnessChars[id] = c
                    case HMCharacteristicTypeHue:              hueChars[id] = c; hasColor = true
                    case HMCharacteristicTypeSaturation:       saturationChars[id] = c
                    case HMCharacteristicTypeColorTemperature: colorTempChars[id] = c; hasTemp = true
                    default: break
                    }
                }

                let light = StageLight(
                    id: id, name: acc.name, room: roomName,
                    supportsColor: hasColor,
                    supportsColorTemp: hasTemp,
                    isVirtual: false, writer: self
                )
                light.isReachable = acc.isReachable
                found.append(light)
                // Pull initial values so the board reflects reality on launch.
                readInitial(into: light)
            }
        }

        lights = found
        availability = found.isEmpty ? .noHomes : .ready
    }

    private func lightbulbService(in acc: HMAccessory) -> HMService? {
        acc.services.first { $0.serviceType == HMServiceTypeLightbulb }
    }

    private func readInitial(into light: StageLight) {
        let id = light.id
        powerChars[id]?.readValue { _ in
            DispatchQueue.main.async { if let v = self.powerChars[id]?.value as? Bool { light.isOn = v } }
        }
        brightnessChars[id]?.readValue { _ in
            DispatchQueue.main.async { if let v = self.brightnessChars[id]?.value as? Int { light.brightness = Double(v) / 100 } }
        }
        hueChars[id]?.readValue { _ in
            DispatchQueue.main.async { if let v = self.hueChars[id]?.value as? Double { light.hue = v } }
        }
        saturationChars[id]?.readValue { _ in
            DispatchQueue.main.async { if let v = self.saturationChars[id]?.value as? Double { light.saturation = v / 100 } }
        }
    }

    // MARK: Writing (LightWriter)
    nonisolated func write(state: LightState, to lightID: String) async {
        await MainActor.run { self.performWrite(state, lightID) }
    }

    private func performWrite(_ s: LightState, _ id: String) {
        // Power first, then the rest only when on.
        if let p = powerChars[id] { p.writeValue(s.isOn) { _ in } }
        guard s.isOn else { return }
        if let b = brightnessChars[id] {
            b.writeValue(Int((s.brightness * 100).rounded())) { _ in }
        }
        if let h = hueChars[id] {
            h.writeValue(s.hue) { _ in }
        }
        if let sat = saturationChars[id] {
            sat.writeValue(Int((s.saturation * 100).rounded())) { _ in }
        }
    }
}

// MARK: - Delegates
//
// HomeKit invokes these on the main thread, but the delegate protocols aren't
// main-actor-annotated. We mark each method `nonisolated` and hop explicitly
// onto the main actor, which keeps the conformance free of isolation-crossing
// warnings while staying correct under strict concurrency.
extension HomeKitBridge: HMHomeManagerDelegate {
    nonisolated func homeManagerDidUpdateHomes(_ manager: HMHomeManager) {
        Task { @MainActor in self.refresh() }
    }
    nonisolated func homeManager(_ manager: HMHomeManager,
                                 didUpdate status: HMHomeManagerAuthorizationStatus) {
        Task { @MainActor in self.refresh() }
    }
    nonisolated func homeManagerDidUpdatePrimaryHome(_ manager: HMHomeManager) {
        Task { @MainActor in self.refresh() }
    }
}

extension HomeKitBridge: HMAccessoryDelegate {
    nonisolated func accessoryDidUpdateReachability(_ accessory: HMAccessory) {
        let id = accessory.uniqueIdentifier.uuidString
        let reachable = accessory.isReachable
        Task { @MainActor in
            self.lights.first(where: { $0.id == id })?.isReachable = reachable
        }
    }
    nonisolated func accessory(_ accessory: HMAccessory,
                               service: HMService,
                               didUpdateValueFor characteristic: HMCharacteristic) {
        // Reflect physical / Home-app changes back onto the board.
        let id = accessory.uniqueIdentifier.uuidString
        let type = characteristic.characteristicType
        let value = characteristic.value
        Task { @MainActor in
            guard let light = self.lights.first(where: { $0.id == id }) else { return }
            switch type {
            case HMCharacteristicTypePowerState: if let v = value as? Bool { light.isOn = v }
            case HMCharacteristicTypeBrightness: if let v = value as? Int { light.brightness = Double(v) / 100 }
            case HMCharacteristicTypeHue: if let v = value as? Double { light.hue = v }
            case HMCharacteristicTypeSaturation: if let v = value as? Double { light.saturation = v / 100 }
            default: break
            }
        }
    }
}
