import SwiftUI
import SwiftData

struct RootView: View {
    @EnvironmentObject var board: LightBoard
    @Environment(\.modelContext) private var context
    @Query(sort: \Cue.sortIndex) private var cues: [Cue]

    var body: some View {
        TabView {
            BoardView()
                .tabItem { Label("Le tableau", systemImage: "slider.horizontal.below.square.filled.and.square") }

            SpectacleView()
                .tabItem { Label("Spectacle", systemImage: "play.rectangle.on.rectangle.fill") }

            StudioView()
                .tabItem { Label("La régie", systemImage: "lightbulb.led.fill") }
        }
        .task { seedTemplatesIfNeeded() }
    }

    // Seed the built-in cue templates the first time the app runs so the board
    // is never empty.
    private func seedTemplatesIfNeeded() {
        guard cues.isEmpty else { return }
        for (i, t) in CueTemplates.all.enumerated() {
            let cue = CueTemplates.makeCue(t, lights: board.lights)
            cue.sortIndex = i
            context.insert(cue)
        }
        try? context.save()
    }
}
