import SwiftUI
import SwiftData

enum Screen: String, CaseIterable, Identifiable {
    case profiles
    case compatibility
    case builder

    var id: String { rawValue }

    var title: String {
        switch self {
        case .profiles: return "Profiles"
        case .compatibility: return "Compatibility"
        case .builder: return "Playlist Builder"
        }
    }

    var systemImage: String {
        switch self {
        case .profiles: return "person.2"
        case .compatibility: return "heart.text.square"
        case .builder: return "music.note.list"
        }
    }
}

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(MatchStore.self) private var matchStore
    @Query(sort: \Profile.slot) private var profiles: [Profile]
    @State private var selection: Screen? = .profiles

    var body: some View {
        NavigationSplitView {
            List(Screen.allCases, selection: $selection) { screen in
                Label(screen.title, systemImage: screen.systemImage)
                    .tag(screen)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            switch selection ?? .profiles {
            case .profiles:
                ProfileSwitcherView()
            case .compatibility:
                CompatibilityOverviewView()
            case .builder:
                PlaylistBuilderView()
            }
        }
        .navigationTitle("Harmony")
        .task {
            ensureProfilesExist()
            matchStore.recompute(profiles: profiles)
        }
    }

    private func ensureProfilesExist() {
        guard profiles.isEmpty else { return }
        modelContext.insert(Profile(name: "Person A", slot: 1))
        modelContext.insert(Profile(name: "Person B", slot: 2))
        try? modelContext.save()
    }
}
