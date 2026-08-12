import SwiftUI
import SwiftData

@main
struct HarmonyApp: App {
    @State private var matchStore = MatchStore()
    @State private var syncCoordinator = SyncCoordinator()
    @State private var playback = PlaybackService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(matchStore)
                .environment(syncCoordinator)
                .environment(playback)
                .frame(minWidth: 900, minHeight: 600)
        }
        .modelContainer(for: [Profile.self, SnapshotTrack.self, SnapshotMeta.self])
    }
}
