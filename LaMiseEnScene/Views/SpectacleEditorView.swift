import SwiftUI
import SwiftData

struct SpectacleEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let spectacle: Spectacle?
    let cues: [Cue]

    @State private var name = ""
    @State private var loops = false
    @State private var steps: [SpectacleStep] = []
    @State private var pickingCue = false

    private var cuesByID: [UUID: Cue] { Dictionary(uniqueKeysWithValues: cues.map { ($0.id, $0) }) }

    var body: some View {
        NavigationStack {
            ZStack {
                Stage.backdrop
                List {
                    Section {
                        TextField("Nom du spectacle", text: $name)
                            .font(.headline)
                        Toggle("Jouer en boucle", isOn: $loops).tint(Stage.brass)
                    }
                    .listRowBackground(Stage.deskPanel)

                    Section {
                        ForEach($steps) { $step in
                            StepRow(step: $step, cue: cuesByID[step.cueID])
                        }
                        .onDelete { steps.remove(atOffsets: $0) }
                        .onMove { steps.move(fromOffsets: $0, toOffset: $1) }

                        Button {
                            pickingCue = true
                        } label: {
                            Label("Ajouter un cue", systemImage: "plus.circle.fill")
                                .foregroundStyle(Stage.brass)
                        }
                    } header: {
                        Text("Séquence (\(Int(totalDuration))s)")
                    }
                    .listRowBackground(Stage.deskPanel)
                }
                .scrollContentBackground(.hidden)
                .environment(\.editMode, .constant(.active))
            }
            .navigationTitle(spectacle == nil ? "Nouveau spectacle" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: save)
                        .fontWeight(.bold)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || steps.isEmpty)
                }
            }
            .sheet(isPresented: $pickingCue) {
                CuePickerSheet(cues: cues) { cue in
                    steps.append(SpectacleStep(cueID: cue.id, cueName: cue.name))
                }
            }
            .onAppear(perform: load)
        }
    }

    private var totalDuration: Double { steps.reduce(0) { $0 + $1.crossfade + $1.hold } }

    private func load() {
        if let spectacle {
            name = spectacle.name; loops = spectacle.loops; steps = spectacle.steps
        }
    }

    private func save() {
        if let spectacle {
            spectacle.name = name; spectacle.loops = loops; spectacle.steps = steps
        } else {
            let new = Spectacle(name: name, steps: steps, loops: loops)
            new.sortIndex = (try? context.fetchCount(FetchDescriptor<Spectacle>())) ?? 0
            context.insert(new)
        }
        try? context.save()
        dismiss()
    }
}

private struct StepRow: View {
    @Binding var step: SpectacleStep
    let cue: Cue?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(cue?.summaryColor ?? Stage.deskRaised)
                    .frame(width: 30, height: 30)
                    .overlay(Image(systemName: cue?.symbol ?? "questionmark")
                        .font(.caption2).foregroundStyle(.white))
                Text(step.cueName).font(.stageLabel(15)).foregroundStyle(Stage.chalk)
            }
            HStack {
                Label("Fondu", systemImage: "circle.lefthalf.filled").font(.caption).foregroundStyle(Stage.chalkDim)
                Slider(value: $step.crossfade, in: 0...8).tint(Stage.brass)
                Text("\(step.crossfade, specifier: "%.1f")s").font(.deskMono(11)).foregroundStyle(Stage.chalkDim).frame(width: 38)
            }
            HStack {
                Label("Tenue", systemImage: "pause.circle").font(.caption).foregroundStyle(Stage.chalkDim)
                Slider(value: $step.hold, in: 0.5...20).tint(Stage.brass)
                Text("\(step.hold, specifier: "%.1f")s").font(.deskMono(11)).foregroundStyle(Stage.chalkDim).frame(width: 38)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct CuePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let cues: [Cue]
    let onPick: (Cue) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                Stage.backdrop
                List {
                    ForEach(cues) { cue in
                        Button {
                            onPick(cue); dismiss()
                        } label: {
                            HStack {
                                Image(systemName: cue.symbol).foregroundStyle(cue.accent)
                                Text(cue.name).foregroundStyle(Stage.chalk)
                                Spacer()
                                RoundedRectangle(cornerRadius: 5).fill(cue.summaryColor).frame(width: 36, height: 22)
                            }
                        }
                        .listRowBackground(Stage.deskPanel)
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Choisir un cue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } } }
        }
    }
}
