import SwiftUI
import Combine

// MARK: - LightBoard
//
// The director's desk. Holds the active set of StageLights (HomeKit when
// available, otherwise a simulated set), applies cues with cross-fades, runs
// spectacles, and exposes the live state for the stage visualisation.
@MainActor
final class LightBoard: ObservableObject {

    enum Source: Equatable { case homeKit, simulated }

    @Published private(set) var lights: [StageLight] = []
    @Published private(set) var source: Source = .simulated
    @Published private(set) var homeKitAvailability: HomeKitBridge.Availability = .unknown

    // Spectacle playback state, surfaced to the UI.
    @Published var isPlaying = false
    @Published var currentStepIndex: Int? = nil
    @Published var playingSpectacleName: String = ""

    let homeKit = HomeKitBridge()
    private var cancellables = Set<AnyCancellable>()

    // The fade/playback driver.
    private var fadeTask: Task<Void, Never>?
    private var spectacleTask: Task<Void, Never>?

    init() {
        // Build the simulated board immediately so the app is alive in the
        // Simulator and before any HomeKit permission resolves.
        buildSimulatedBoard()

        // Adopt HomeKit lights the moment they appear.
        homeKit.$availability
            .receive(on: RunLoop.main)
            .sink { [weak self] avail in self?.adopt(avail) }
            .store(in: &cancellables)
        homeKit.$lights
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.adopt(self?.homeKit.availability ?? .unknown) }
            .store(in: &cancellables)
    }

    private func adopt(_ avail: HomeKitBridge.Availability) {
        homeKitAvailability = avail
        switch avail {
        case .ready where !homeKit.lights.isEmpty:
            lights = homeKit.lights
            source = .homeKit
        case .noHomes, .denied, .unknown, .ready:
            if source != .homeKit { buildSimulatedBoard() }
        }
    }

    /// Ask HomeKit for permission / fresh discovery (called from the UI).
    func connectHomeKit() { homeKit.refresh() }

    /// Force the simulated board even if HomeKit is present (demo / preview).
    func useSimulatedBoard() {
        buildSimulatedBoard()
    }

    // MARK: Simulated board
    private func buildSimulatedBoard() {
        let specs: [(String, String)] = [
            ("Plafonnier", "Salon"),
            ("Lampadaire", "Salon"),
            ("Applique gauche", "Salon"),
            ("Applique droite", "Salon"),
            ("Comptoir", "Cuisine"),
            ("Suspension", "Cuisine"),
            ("Chevet", "Chambre"),
            ("Néon studio", "Atelier")
        ]
        let built = specs.map { name, room in
            StageLight(id: "virt-\(name)", name: name, room: room,
                       supportsColor: true, supportsColorTemp: true,
                       isVirtual: true, writer: nil)
        }
        // Give the virtual stage a warm resting glow.
        for (i, l) in built.enumerated() {
            l.isOn = true
            l.brightness = 0.45 + Double(i % 3) * 0.12
            l.hue = 34
            l.saturation = 0.30
        }
        lights = built
        source = .simulated
    }

    var rooms: [String] {
        var seen = Set<String>(), order: [String] = []
        for l in lights where !seen.contains(l.room) { seen.insert(l.room); order.append(l.room) }
        return order
    }

    func lights(in room: String) -> [StageLight] { lights.filter { $0.room == room } }
    func light(id: String) -> StageLight? { lights.first { $0.id == id } }

    // MARK: Capture
    /// Snapshot the whole board into a list of LightStates for a new cue.
    func captureStates() -> [LightState] { lights.map { $0.snapshot } }

    // MARK: Applying a cue
    /// Apply a cue, optionally cross-fading over `duration` seconds.
    func apply(_ cue: Cue, crossfade duration: Double = 0.0) {
        stopFade()
        let targets = cue.states
        guard duration > 0.01 else {
            for s in targets { light(id: s.lightID)?.apply(s) }
            return
        }
        // Capture starting states for every targeted light.
        let starts: [(StageLight, LightState, LightState)] = targets.compactMap { t in
            guard let l = light(id: t.lightID) else { return nil }
            return (l, l.snapshot, t)
        }
        fadeTask = Task { [weak self] in
            await self?.runFade(starts, duration: duration)
        }
    }

    private func runFade(_ pairs: [(StageLight, LightState, LightState)], duration: Double) async {
        let fps = 30.0
        let frames = max(1, Int(duration * fps))
        for f in 1...frames {
            if Task.isCancelled { return }
            let t = Double(f) / Double(frames)
            for (light, from, to) in pairs {
                let b = from.blended(toward: to, t)
                light.setDisplay(isOn: b.isOn, brightness: b.brightness,
                                 hue: b.hue, saturation: b.saturation)
            }
            try? await Task.sleep(nanoseconds: UInt64(1_000_000_000 / fps))
        }
        // Land exactly on target and write once to hardware.
        for (light, _, to) in pairs { light.apply(to) }
    }

    private func stopFade() { fadeTask?.cancel(); fadeTask = nil }

    // MARK: Blackout / full
    func blackout() {
        stopFade()
        for l in lights {
            var s = l.snapshot; s.isOn = false
            l.apply(s)
        }
    }

    // MARK: Spectacle playback
    func play(_ spectacle: Spectacle, cuesByID: [UUID: Cue]) {
        stopSpectacle()
        let steps = spectacle.steps
        guard !steps.isEmpty else { return }
        isPlaying = true
        playingSpectacleName = spectacle.name
        spectacleTask = Task { [weak self] in
            guard let self else { return }
            repeat {
                for (i, step) in steps.enumerated() {
                    if Task.isCancelled { break }
                    await MainActor.run { self.currentStepIndex = i }
                    if let cue = cuesByID[step.cueID] {
                        self.apply(cue, crossfade: step.crossfade)
                    }
                    let wait = step.crossfade + step.hold
                    try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                }
            } while spectacle.loops && !Task.isCancelled
            await MainActor.run {
                self.isPlaying = false
                self.currentStepIndex = nil
                self.playingSpectacleName = ""
            }
        }
    }

    func stopSpectacle() {
        spectacleTask?.cancel(); spectacleTask = nil
        stopFade()
        isPlaying = false
        currentStepIndex = nil
        playingSpectacleName = ""
    }

    // MARK: Beat pulse
    /// Briefly bump brightness on all on-lights, then ease back — used by the
    /// tap-tempo / mic beat to make the room breathe with the music.
    func pulse(intensity: Double = 0.35) {
        for l in lights where l.isOn {
            let base = l.brightness
            let peak = min(1.0, base + intensity)
            l.brightness = peak
            Task { [weak l] in
                try? await Task.sleep(nanoseconds: 90_000_000)
                await MainActor.run { l?.brightness = base }
                l?.commitDisplay()
            }
        }
    }
}
