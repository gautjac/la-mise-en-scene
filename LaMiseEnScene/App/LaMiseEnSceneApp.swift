import SwiftUI
import SwiftData

@main
struct LaMiseEnSceneApp: App {
    @StateObject private var board = LightBoard()

    // SwiftData store for cues & spectacles. Falls back to an in-memory store
    // if the on-disk container can't be created, so the app never fails to open.
    let container: ModelContainer = {
        let schema = Schema([Cue.self, Spectacle.self])
        do {
            return try ModelContainer(for: schema,
                                      configurations: [ModelConfiguration(schema: schema)])
        } catch {
            return try! ModelContainer(
                for: schema,
                configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(board)
                .preferredColorScheme(.dark)
                .tint(Stage.brass)
        }
        .modelContainer(container)
    }
}
