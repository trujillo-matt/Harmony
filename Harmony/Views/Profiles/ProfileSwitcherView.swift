import SwiftUI
import SwiftData

struct ProfileSwitcherView: View {
    @Environment(SyncCoordinator.self) private var syncCoordinator
    @Query(sort: \Profile.slot) private var profiles: [Profile]

    var body: some View {
        @Bindable var coordinator = syncCoordinator
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Profiles")
                    .font(.largeTitle.bold())
                Text("Each person syncs a private local snapshot of their Apple Music data. Both snapshots stay on this Mac — matching happens entirely offline.")
                    .foregroundStyle(.secondary)

                HStack(alignment: .top, spacing: 16) {
                    ForEach(profiles) { profile in
                        ProfileCard(profile: profile)
                    }
                }

                GroupBox {
                    Label {
                        Text("Apple Music has no per-app sign-in. To sync a person, their Apple Account must be the one signed into the Music app on this Mac. Switch accounts in Music › Settings before syncing, then switch back afterwards if needed.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    } icon: {
                        Image(systemName: "info.circle")
                    }
                    .padding(4)
                }
            }
            .padding(24)
            .frame(maxWidth: 760, alignment: .leading)
        }
        .sheet(isPresented: $coordinator.isSheetPresented) {
            SyncFlowSheet()
        }
    }
}

private struct ProfileCard: View {
    @Bindable var profile: Profile
    @Environment(SyncCoordinator.self) private var syncCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Circle()
                    .fill(profile.slot == 1 ? Color.blue.gradient : Color.purple.gradient)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Text(profile.initials)
                            .font(.headline)
                            .foregroundStyle(.white)
                    }
                TextField("Name", text: $profile.name)
                    .textFieldStyle(.plain)
                    .font(.title3.weight(.semibold))
            }

            if let syncedAt = profile.lastSyncedAt {
                Label("Synced \(syncedAt.formatted(.relative(presentation: .named)))", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.callout)
            } else {
                Label("Never synced", systemImage: "circle.dashed")
                    .foregroundStyle(.secondary)
                    .font(.callout)
            }

            if let meta = profile.meta {
                VStack(alignment: .leading, spacing: 4) {
                    statRow("music.note", "\(meta.librarySongCount) library songs")
                    statRow("clock", "\(meta.recentlyPlayedCount) recently played")
                    statRow("flame", "\(meta.heavyRotationCount) heavy rotation")
                    statRow("sparkles", "\(meta.recommendationCandidateCount) discovery candidates")
                }
                .font(.callout)
                .foregroundStyle(.secondary)

                if !meta.subscriptionActive {
                    Label("Subscription was inactive at last sync", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .font(.callout)
                }
                ForEach(meta.warnings, id: \.self) { warning in
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .font(.caption)
                }
            }

            Spacer(minLength: 0)

            Button {
                syncCoordinator.begin(profile: profile)
            } label: {
                Label(
                    profile.hasSnapshot ? "Re-sync Apple Music" : "Sync Apple Music",
                    systemImage: "arrow.triangle.2.circlepath"
                )
                .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 260, alignment: .topLeading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }

    private func statRow(_ icon: String, _ text: String) -> some View {
        Label(text, systemImage: icon)
    }
}

#Preview {
    ProfileSwitcherView()
        .environment(SyncCoordinator())
        .modelContainer(for: Profile.self, inMemory: true)
}
