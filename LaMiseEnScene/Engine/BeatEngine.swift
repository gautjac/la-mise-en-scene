import Foundation
import AVFoundation
import Combine

// MARK: - BeatEngine
//
// Two ways to pulse the lights to music:
//   • Tap-tempo — the user taps a button in time; we average the intervals into
//     a BPM and fire `onBeat` on the metronome.
//   • Mic-beat — we read the microphone level and fire `onBeat` on transients
//     (a kick / clap pushes the running envelope past a threshold).
//
// The mic path is fully guarded: no permission, no engine, no crash. The whole
// feature degrades to tap-tempo, which needs nothing.
@MainActor
final class BeatEngine: ObservableObject {

    enum Mode: String, CaseIterable, Identifiable { case tap, mic; var id: String { rawValue } }

    @Published var mode: Mode = .tap
    @Published var isRunning = false
    @Published var bpm: Double = 0
    @Published var level: Double = 0           // 0…1, for the VU meter
    @Published var micDenied = false

    /// Called on every detected beat — wire this to LightBoard.pulse().
    var onBeat: (() -> Void)?

    private var tapTimes: [Date] = []
    private var metronome: Task<Void, Never>?

    private let audioEngine = AVAudioEngine()
    private var micInstalled = false
    private var lastBeat = Date.distantPast
    private var envelope: Double = 0

    // MARK: Tap tempo
    func tap() {
        let now = Date()
        // Reset if the user paused for a while.
        if let last = tapTimes.last, now.timeIntervalSince(last) > 2.0 { tapTimes.removeAll() }
        tapTimes.append(now)
        if tapTimes.count > 6 { tapTimes.removeFirst(tapTimes.count - 6) }
        onBeat?()   // every tap is itself a beat — feels immediate
        guard tapTimes.count >= 2 else { return }
        var intervals: [Double] = []
        for i in 1..<tapTimes.count {
            intervals.append(tapTimes[i].timeIntervalSince(tapTimes[i-1]))
        }
        let avg = intervals.reduce(0, +) / Double(intervals.count)
        guard avg > 0.05 else { return }
        bpm = min(220, max(40, 60 / avg))
        if isRunning { startMetronome() }   // re-lock tempo
    }

    func startMetronome() {
        metronome?.cancel()
        guard bpm > 0 else { return }
        let interval = 60 / bpm
        metronome = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                if Task.isCancelled { break }
                await MainActor.run { self?.onBeat?() }
            }
        }
    }

    // MARK: Lifecycle
    func start() {
        isRunning = true
        switch mode {
        case .tap:  if bpm > 0 { startMetronome() }
        case .mic:  startMic()
        }
    }

    func stop() {
        isRunning = false
        metronome?.cancel(); metronome = nil
        stopMic()
        level = 0
    }

    // MARK: Microphone beat detection
    private func startMic() {
        AVAudioApplication.requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self else { return }
                if !granted { self.micDenied = true; self.isRunning = false; return }
                self.installMicTap()
            }
        }
    }

    private func installMicTap() {
        guard !micInstalled else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, options: [.mixWithOthers, .defaultToSpeaker])
            try session.setActive(true)
        } catch {
            isRunning = false; return
        }
        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        // Guard against a 0-channel format (Simulator with no input device).
        guard format.channelCount > 0 else { isRunning = false; return }

        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self, let ch = buffer.floatChannelData?[0] else { return }
            let n = Int(buffer.frameLength)
            var sum: Float = 0
            for i in 0..<n { let s = ch[i]; sum += s * s }
            let rms = n > 0 ? sqrt(sum / Float(n)) : 0
            let lvl = min(1.0, Double(rms) * 12)
            Task { @MainActor in self.consume(level: lvl) }
        }
        do {
            audioEngine.prepare()
            try audioEngine.start()
            micInstalled = true
        } catch {
            isRunning = false
        }
    }

    private func consume(level lvl: Double) {
        // Smooth a display level for the VU meter.
        level = level * 0.7 + lvl * 0.3
        // Running envelope; a transient well above it is a beat.
        envelope = max(lvl, envelope * 0.92)
        let now = Date()
        if lvl > 0.18, lvl > envelope * 0.86, now.timeIntervalSince(lastBeat) > 0.22 {
            lastBeat = now
            onBeat?()
        }
    }

    private func stopMic() {
        if micInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            audioEngine.stop()
            micInstalled = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
