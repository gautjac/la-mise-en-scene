import SwiftUI
import SwiftData

struct SpectacleView: View {
    @EnvironmentObject var board: LightBoard
    @Environment(\.modelContext) private var context
    @Query(sort: \Spectacle.sortIndex) private var spectacles: [Spectacle]
    @Query(sort: \Cue.sortIndex) private var cues: [Cue]

    @State private var editing: Spectacle?
    @State private var showingNew = false

    private var cuesByID: [UUID: Cue] { Dictionary(uniqueKeysWithValues: cues.map { ($0.id, $0) }) }

    var body: some View {
        NavigationStack {
            ZStack {
                Stage.backdrop
                ScrollView {
                    VStack(spacing: 18) {
                        StageVisualization(board: board, compact: true)
                            .padding(.horizontal)

                        if board.isPlaying {
                            transportBar.padding(.horizontal)
                        }

                        if spectacles.isEmpty {
                            emptyState
                        }

                        ForEach(spectacles) { spec in
                            SpectacleCard(spectacle: spec,
                                          cuesByID: cuesByID,
                                          isPlaying: board.isPlaying && board.playingSpectacleName == spec.name,
                                          currentStep: board.currentStepIndex) {
                                board.play(spec, cuesByID: cuesByID)
                            } onStop: {
                                board.stopSpectacle()
                            } onEdit: {
                                editing = spec
                            } onDelete: {
                                context.delete(spec); try? context.save()
                            }
                        }
                    }
                    .padding(.vertical)
                }
            }
            .navigationTitle("Spectacle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingNew = true } label: { Image(systemName: "plus") }
                        .disabled(cues.isEmpty)
                }
            }
            .sheet(item: $editing) { spec in
                SpectacleEditorView(spectacle: spec, cues: cues)
            }
            .sheet(isPresented: $showingNew) {
                SpectacleEditorView(spectacle: nil, cues: cues)
            }
            .onDisappear { board.stopSpectacle() }
        }
    }

    private var transportBar: some View {
        DeskPanel {
            HStack(spacing: 14) {
                ProgressView().tint(Stage.brass)
                VStack(alignment: .leading) {
                    Text(board.playingSpectacleName).font(.stageLabel(15)).foregroundStyle(Stage.chalk)
                    Text("Étape \((board.currentStepIndex ?? 0) + 1)").font(.deskMono(11)).foregroundStyle(Stage.chalkDim)
                }
                Spacer()
                Button { board.stopSpectacle() } label: {
                    Image(systemName: "stop.fill").font(.title3)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Color.red.opacity(0.85)))
                        .foregroundStyle(.white)
                }
            }
            .padding(14)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "play.rectangle.on.rectangle")
                .font(.system(size: 44)).foregroundStyle(Stage.brassDim)
            Text("Aucun spectacle").font(.stageTitle(22)).foregroundStyle(Stage.chalk)
            Text(cues.isEmpty
                 ? "Crée d'abord des cues sur le tableau."
                 : "Enchaîne tes cues en un spectacle lumineux.")
                .font(.subheadline).foregroundStyle(Stage.chalkDim)
                .multilineTextAlignment(.center)
            if !cues.isEmpty {
                Button { showingNew = true } label: {
                    Label("Composer un spectacle", systemImage: "plus.circle.fill")
                }
                .buttonStyle(.borderedProminent).tint(Stage.velvetGlow)
            }
        }
        .padding(40)
    }
}

// MARK: - Spectacle card
private struct SpectacleCard: View {
    let spectacle: Spectacle
    let cuesByID: [UUID: Cue]
    let isPlaying: Bool
    let currentStep: Int?
    let onPlay: () -> Void
    let onStop: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        DeskPanel {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(spectacle.name)
                            .font(.system(size: 18, weight: .bold, design: .serif))
                            .foregroundStyle(Stage.chalk)
                        Text("\(spectacle.steps.count) étapes · \(Int(spectacle.totalDuration))s\(spectacle.loops ? " · boucle" : "")")
                            .font(.deskMono(11)).foregroundStyle(Stage.chalkDim)
                    }
                    Spacer()
                    Menu {
                        Button("Modifier", systemImage: "slider.horizontal.3", action: onEdit)
                        Button("Supprimer", systemImage: "trash", role: .destructive, action: onDelete)
                    } label: {
                        Image(systemName: "ellipsis.circle").foregroundStyle(Stage.chalkDim)
                    }
                }
                // Timeline of cue swatches.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(spectacle.steps.enumerated()), id: \.element.id) { idx, step in
                            let cue = cuesByID[step.cueID]
                            VStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: 7)
                                    .fill(cue?.summaryColor ?? Stage.deskRaised)
                                    .frame(width: 54, height: 40)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7)
                                            .stroke(isPlaying && currentStep == idx ? Stage.brass : .white.opacity(0.08),
                                                    lineWidth: isPlaying && currentStep == idx ? 2.5 : 1)
                                    )
                                    .overlay(Image(systemName: cue?.symbol ?? "questionmark")
                                        .font(.caption).foregroundStyle(.white.opacity(0.9)))
                                Text(step.cueName).font(.system(size: 9)).foregroundStyle(Stage.chalkDim)
                                    .lineLimit(1).frame(width: 54)
                            }
                            if idx < spectacle.steps.count - 1 {
                                Image(systemName: "arrow.right").font(.caption2).foregroundStyle(Stage.brassDim)
                            }
                        }
                    }
                }
                Button(action: isPlaying ? onStop : onPlay) {
                    Label(isPlaying ? "Arrêter" : "Lancer le spectacle",
                          systemImage: isPlaying ? "stop.fill" : "play.fill")
                        .font(.stageLabel()).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(isPlaying ? .red : Stage.velvetGlow)
            }
            .padding(16)
        }
        .padding(.horizontal)
    }
}
