import SwiftUI
import HomeKit

// La régie — the control room. HomeKit connection status, the full light list,
// and individual live control.
struct StudioView: View {
    @EnvironmentObject var board: LightBoard

    var body: some View {
        NavigationStack {
            ZStack {
                Stage.backdrop
                ScrollView {
                    VStack(spacing: 18) {
                        StageVisualization(board: board, compact: false)
                            .padding(.horizontal)

                        homeKitCard.padding(.horizontal)

                        ForEach(board.rooms, id: \.self) { room in
                            VStack(alignment: .leading, spacing: 10) {
                                GravureLabel(text: room)
                                ForEach(board.lights(in: room)) { light in
                                    LiveLightRow(light: light)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    .padding(.vertical)
                }
            }
            .navigationTitle("La régie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }

    private var homeKitCard: some View {
        DeskPanel {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: board.source == .homeKit ? "house.fill" : "theatermasks.fill")
                        .font(.title2).foregroundStyle(Stage.brass)
                    VStack(alignment: .leading) {
                        Text(board.source == .homeKit ? "HomeKit connecté" : "Régie simulée")
                            .font(.stageLabel(16)).foregroundStyle(Stage.chalk)
                        Text(statusText).font(.caption).foregroundStyle(Stage.chalkDim)
                    }
                    Spacer()
                }
                Text(explainText)
                    .font(.footnote).foregroundStyle(Stage.chalkDim)
                HStack {
                    Button {
                        board.connectHomeKit()
                    } label: {
                        Label("Lire la maison", systemImage: "arrow.clockwise")
                            .font(.stageLabel())
                    }
                    .buttonStyle(.borderedProminent).tint(Stage.velvetGlow)

                    Button {
                        board.useSimulatedBoard()
                    } label: {
                        Label("Scène simulée", systemImage: "theatermasks")
                            .font(.stageLabel())
                    }
                    .buttonStyle(.bordered).tint(Stage.brass)
                }
            }
            .padding(16)
        }
    }

    private var statusText: String {
        switch board.homeKitAvailability {
        case .unknown: return "Recherche…"
        case .ready: return "\(board.homeKit.lights.count) ampoules trouvées"
        case .noHomes: return "Aucune ampoule HomeKit"
        case .denied: return "Accès refusé"
        }
    }

    private var explainText: String {
        switch board.homeKitAvailability {
        case .ready where board.source == .homeKit:
            return "Tes cues pilotent directement tes vraies ampoules."
        case .denied:
            return "HomeKit est refusé ou indisponible — la régie simulée prend le relais, tout reste démontrable."
        default:
            return "Aucune ampoule connectée : la scène simulée te laisse bâtir et lancer tout le spectacle. Branche des ampoules HomeKit (ou Matter) et appuie sur « Lire la maison »."
        }
    }
}

// MARK: - Live, single-light control row
struct LiveLightRow: View {
    @ObservedObject var light: StageLight

    var body: some View {
        DeskPanel {
            VStack(spacing: 10) {
                HStack {
                    Circle().fill(light.displayColor).frame(width: 20, height: 20)
                        .overlay(Circle().stroke(.white.opacity(0.3), lineWidth: 1))
                        .shadow(color: light.isOn ? light.displayColor : .clear, radius: 8)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(light.name).font(.stageLabel(15)).foregroundStyle(Stage.chalk)
                        Text(light.isVirtual ? "virtuelle" : (light.isReachable ? "en ligne" : "hors ligne"))
                            .font(.system(size: 9)).foregroundStyle(light.isReachable ? Stage.chalkDim : .red)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { light.isOn },
                        set: { v in var s = light.snapshot; s.isOn = v; light.apply(s) }
                    )).labelsHidden().tint(Stage.brass)
                }
                if light.isOn {
                    HStack(spacing: 10) {
                        Image(systemName: "sun.max.fill").font(.caption).foregroundStyle(Stage.chalkDim)
                        Slider(value: Binding(
                            get: { light.brightness },
                            set: { v in var s = light.snapshot; s.brightness = v; light.apply(s) }
                        ), in: 0...1).tint(Stage.brass)
                    }
                    if light.supportsColor {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Stage.gels) { gel in
                                    Circle().fill(gel.color).frame(width: 24, height: 24)
                                        .overlay(Circle().stroke(.white.opacity(0.15), lineWidth: 1))
                                        .onTapGesture {
                                            var s = light.snapshot; s.hue = gel.hue; s.saturation = gel.sat
                                            light.apply(s)
                                        }
                                }
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
    }
}
