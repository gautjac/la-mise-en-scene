import SwiftUI
import SwiftData

struct CueEditorView: View {
    @EnvironmentObject var board: LightBoard
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    // nil = creating a new cue.
    let cue: Cue?

    @State private var name: String = ""
    @State private var symbol: String = "theatermasks.fill"
    @State private var accentHex: String = "#E0A24A"
    // Working copy of per-light states, keyed by light id.
    @State private var states: [String: LightState] = [:]

    private let symbols = ["theatermasks.fill", "fork.knife", "film.fill", "sunrise.fill",
                           "party.popper.fill", "brain.head.profile", "moon.stars.fill",
                           "sparkles", "music.note", "flame.fill", "leaf.fill", "star.fill"]

    var body: some View {
        NavigationStack {
            ZStack {
                Stage.backdrop
                ScrollView {
                    VStack(spacing: 18) {
                        identityCard
                        ForEach(board.rooms, id: \.self) { room in
                            roomSection(room)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle(cue == nil ? "Nouveau cue" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                        .fontWeight(.bold)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        // Capture the board's live look into the editor.
                        for l in board.lights { states[l.id] = l.snapshot }
                    } label: { Image(systemName: "camera.viewfinder") }
                }
            }
            .onAppear(perform: load)
        }
    }

    private var identityCard: some View {
        DeskPanel {
            VStack(alignment: .leading, spacing: 14) {
                TextField("Nom du cue", text: $name)
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundStyle(Stage.chalk)
                    .textFieldStyle(.plain)
                GravureLabel(text: "Icône")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(symbols, id: \.self) { sym in
                            Image(systemName: sym)
                                .font(.title3)
                                .frame(width: 42, height: 42)
                                .background(Circle().fill(symbol == sym ? Stage.brass.opacity(0.25) : Stage.deskRaised))
                                .foregroundStyle(symbol == sym ? Stage.brass : Stage.chalkDim)
                                .overlay(Circle().stroke(symbol == sym ? Stage.brass : .clear, lineWidth: 1.5))
                                .onTapGesture { symbol = sym }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func roomSection(_ room: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            GravureLabel(text: room)
            ForEach(board.lights(in: room)) { light in
                if let binding = stateBinding(for: light) {
                    LightFaderRow(light: light, state: binding)
                }
            }
        }
    }

    // MARK: State plumbing
    private func stateBinding(for light: StageLight) -> Binding<LightState>? {
        if states[light.id] == nil { states[light.id] = light.snapshot }
        return Binding(
            get: { states[light.id] ?? light.snapshot },
            set: { states[light.id] = $0 }
        )
    }

    private func load() {
        if let cue {
            name = cue.name; symbol = cue.symbol; accentHex = cue.accentHex
            for s in cue.states { states[s.lightID] = s }
        } else {
            name = ""
            for l in board.lights { states[l.id] = l.snapshot }
        }
        // Ensure every current light has a state row.
        for l in board.lights where states[l.id] == nil { states[l.id] = l.snapshot }
    }

    private func save() {
        // Derive accent from the brightest coloured light for the card tint.
        let ordered = board.lights.compactMap { states[$0.id] }
        if let lead = ordered.filter({ $0.isOn }).max(by: { $0.brightness < $1.brightness }) {
            accentHex = lead.color.hexString
        }
        let list = ordered
        if let cue {
            cue.name = name; cue.symbol = symbol; cue.accentHex = accentHex
            cue.states = list
            cue.isTemplate = false
        } else {
            let new = Cue(name: name, symbol: symbol, accentHex: accentHex, states: list)
            new.sortIndex = (try? context.fetchCount(FetchDescriptor<Cue>())) ?? 0
            context.insert(new)
        }
        try? context.save()
        dismiss()
    }
}

// MARK: - One light's fader + gel picker
struct LightFaderRow: View {
    @ObservedObject var light: StageLight
    @Binding var state: LightState

    var body: some View {
        DeskPanel {
            VStack(spacing: 12) {
                HStack {
                    Circle().fill(state.renderedColor).frame(width: 18, height: 18)
                        .overlay(Circle().stroke(.white.opacity(0.3), lineWidth: 1))
                    Text(light.name).font(.stageLabel(15)).foregroundStyle(Stage.chalk)
                    Spacer()
                    Toggle("", isOn: $state.isOn).labelsHidden().tint(Stage.brass)
                }
                if state.isOn {
                    // Brightness fader.
                    HStack(spacing: 10) {
                        Image(systemName: "sun.min.fill").foregroundStyle(Stage.chalkDim).font(.caption)
                        Slider(value: $state.brightness, in: 0...1)
                            .tint(Stage.brass)
                        Text("\(Int(state.brightness * 100))")
                            .font(.deskMono(11)).foregroundStyle(Stage.chalkDim).frame(width: 30)
                    }
                    if light.supportsColor {
                        // Gel swatch row.
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Stage.gels) { gel in
                                    Button {
                                        state.hue = gel.hue; state.saturation = gel.sat
                                    } label: {
                                        Circle()
                                            .fill(gel.color)
                                            .frame(width: 26, height: 26)
                                            .overlay(Circle().stroke(.white.opacity(isSelected(gel) ? 0.9 : 0.15),
                                                                     lineWidth: isSelected(gel) ? 2.5 : 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        // Fine hue + saturation.
                        HStack(spacing: 10) {
                            Image(systemName: "paintpalette").foregroundStyle(Stage.chalkDim).font(.caption)
                            Slider(value: $state.hue, in: 0...360).tint(state.color)
                            Slider(value: $state.saturation, in: 0...1).tint(Stage.chalkDim)
                        }
                    }
                }
            }
            .padding(14)
        }
        .animation(.easeInOut(duration: 0.2), value: state.isOn)
    }

    private func isSelected(_ gel: GelSwatch) -> Bool {
        abs(state.hue - gel.hue) < 4 && abs(state.saturation - gel.sat) < 0.05
    }
}

// MARK: - Color → hex
extension Color {
    var hexString: String {
        #if canImport(UIKit)
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r*255), Int(g*255), Int(b*255))
        #else
        return "#E0A24A"
        #endif
    }
}
