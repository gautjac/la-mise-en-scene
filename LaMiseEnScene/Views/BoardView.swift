import SwiftUI
import SwiftData

struct BoardView: View {
    @EnvironmentObject var board: LightBoard
    @Environment(\.modelContext) private var context
    @Query(sort: \Cue.sortIndex) private var cues: [Cue]

    @StateObject private var beat = BeatEngine()
    @State private var editingCue: Cue?
    @State private var showingNewCue = false
    @State private var appliedCueID: UUID?
    @State private var crossfadeOn = true

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        NavigationStack {
            ZStack {
                Stage.backdrop
                ScrollView {
                    VStack(spacing: 20) {
                        // Live stage monitor.
                        StageVisualization(board: board, compact: true)
                            .padding(.horizontal)
                            .overlay(alignment: .topLeading) {
                                sourceBadge.padding(22)
                            }

                        beatBar.padding(.horizontal)

                        // Cue board.
                        HStack {
                            GravureLabel(text: "Les cues")
                            Spacer()
                            Button {
                                showingNewCue = true
                            } label: {
                                Label("Nouveau", systemImage: "plus.circle.fill")
                                    .font(.stageLabel())
                            }
                            .tint(Stage.brass)
                        }
                        .padding(.horizontal)

                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(cues) { cue in
                                CueCard(cue: cue,
                                        isApplied: appliedCueID == cue.id) {
                                    apply(cue)
                                } onEdit: {
                                    editingCue = cue
                                }
                            }
                        }
                        .padding(.horizontal)

                        // Master row.
                        masterRow.padding()
                    }
                    .padding(.vertical)
                }
            }
            .navigationTitle("La Mise en scène")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .sheet(item: $editingCue) { cue in
                CueEditorView(cue: cue).environmentObject(board)
            }
            .sheet(isPresented: $showingNewCue) {
                CueEditorView(cue: nil).environmentObject(board)
            }
            .onAppear { wireBeat() }
            .onDisappear { beat.stop() }
        }
    }

    private var sourceBadge: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(board.source == .homeKit ? Color.green : Stage.brass)
                .frame(width: 7, height: 7)
            Text(board.source == .homeKit ? "HomeKit · \(board.lights.count) lampes" : "Régie simulée")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(Stage.chalk)
        }
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(Capsule().fill(.black.opacity(0.55)))
    }

    // MARK: Beat bar
    private var beatBar: some View {
        DeskPanel {
            HStack(spacing: 14) {
                Picker("", selection: $beat.mode) {
                    Text("Tap").tag(BeatEngine.Mode.tap)
                    Text("Micro").tag(BeatEngine.Mode.mic)
                }
                .pickerStyle(.segmented)
                .frame(width: 130)
                .onChange(of: beat.mode) { _, _ in if beat.isRunning { beat.stop(); beat.start() } }

                if beat.mode == .tap {
                    Button { beat.tap() } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "hand.tap.fill")
                            Text(beat.bpm > 0 ? "\(Int(beat.bpm)) BPM" : "Tape").font(.deskMono(11))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Stage.velvetGlow)
                } else {
                    VUMeter(level: beat.level)
                        .frame(maxWidth: .infinity)
                }

                Button {
                    beat.isRunning ? beat.stop() : beat.start()
                } label: {
                    Image(systemName: beat.isRunning ? "stop.fill" : "waveform.path")
                        .font(.title3)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(beat.isRunning ? Color.red.opacity(0.85) : Stage.deskRaised))
                        .foregroundStyle(Stage.chalk)
                }
            }
            .padding(14)
        }
        .overlay(alignment: .bottom) {
            if beat.micDenied {
                Text("Micro refusé — utilise le tap-tempo.")
                    .font(.system(size: 10)).foregroundStyle(.red).offset(y: 14)
            }
        }
    }

    private var masterRow: some View {
        HStack(spacing: 12) {
            Button {
                withAnimation { board.blackout() }
            } label: {
                Label("Black-out", systemImage: "moon.fill")
                    .font(.stageLabel()).frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered).tint(.gray)

            Toggle(isOn: $crossfadeOn) {
                Label("Fondu", systemImage: "circle.lefthalf.filled")
                    .font(.stageLabel())
            }
            .tint(Stage.brass)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Actions
    private func apply(_ cue: Cue) {
        appliedCueID = cue.id
        board.apply(cue, crossfade: crossfadeOn ? 1.4 : 0)
        let gen = UIImpactFeedbackGenerator(style: .medium); gen.impactOccurred()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            if appliedCueID == cue.id { appliedCueID = nil }
        }
    }

    private func wireBeat() {
        beat.onBeat = { [weak board] in board?.pulse(intensity: 0.4) }
    }
}

// MARK: - Cue card
private struct CueCard: View {
    let cue: Cue
    let isApplied: Bool
    let onTap: () -> Void
    let onEdit: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: cue.symbol)
                        .font(.title2)
                        .foregroundStyle(cue.accent)
                    Spacer()
                    Button(action: onEdit) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.footnote)
                            .foregroundStyle(Stage.chalkDim)
                            .padding(6)
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 8)
                Text(cue.name)
                    .font(.system(size: 17, weight: .bold, design: .serif))
                    .foregroundStyle(Stage.chalk)
                    .lineLimit(1)
                // Gel preview strip.
                HStack(spacing: 3) {
                    ForEach(cue.states.prefix(6)) { s in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(s.renderedColor)
                            .frame(height: 8)
                    }
                    if cue.states.isEmpty {
                        RoundedRectangle(cornerRadius: 2).fill(Stage.deskRaised).frame(height: 8)
                    }
                }
            }
            .padding(14)
            .frame(height: 130, alignment: .topLeading)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Stage.deskPanel)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(RadialGradient(colors: [cue.summaryColor.opacity(0.22), .clear],
                                                 center: .bottomLeading, startRadius: 5, endRadius: 160))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(isApplied ? cue.accent : Color.white.opacity(0.06),
                                    lineWidth: isApplied ? 2 : 1)
                    )
                    .shadow(color: isApplied ? cue.accent.opacity(0.5) : .black.opacity(0.4),
                            radius: isApplied ? 16 : 8, y: 5)
            )
            .scaleEffect(isApplied ? 1.03 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isApplied)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - VU meter
struct VUMeter: View {
    var level: Double
    var body: some View {
        GeometryReader { geo in
            let bars = 16
            HStack(spacing: 3) {
                ForEach(0..<bars, id: \.self) { i in
                    let threshold = Double(i) / Double(bars)
                    let lit = level >= threshold
                    let color: Color = i > bars - 4 ? .red : (i > bars - 8 ? .yellow : .green)
                    RoundedRectangle(cornerRadius: 1)
                        .fill(lit ? color : Stage.groove)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: geo.size.height)
        }
        .frame(height: 30)
        .animation(.linear(duration: 0.05), value: level)
    }
}
