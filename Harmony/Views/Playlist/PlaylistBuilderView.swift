import SwiftUI
import SwiftData

struct PlaylistBuilderView: View {
    @Environment(MatchStore.self) private var matchStore
    @Environment(PlaybackService.self) private var playback
    @Query(sort: \Profile.slot) private var profiles: [Profile]
    @State private var model = PlaylistBuilderModel()

    var body: some View {
        Group {
            if matchStore.bothSynced {
                builder
            } else {
                ContentUnavailableView(
                    "Sync both profiles first",
                    systemImage: "person.2.slash",
                    description: Text("Playlists are generated from the two cached snapshots. Sync both people on the Profiles screen.")
                )
            }
        }
        .task {
            matchStore.recompute(profiles: profiles)
        }
    }

    private var builder: some View {
        @Bindable var model = model
        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Playlist Builder")
                    .font(.largeTitle.bold())

                HStack(alignment: .firstTextBaseline, spacing: 20) {
                    Picker("Genre", selection: $model.selectedGenre) {
                        Text("Choose a genre…").tag(String?.none)
                        ForEach(matchStore.genres) { genre in
                            Text("\(genre.name)  (\(genre.countA) · \(genre.countB))")
                                .tag(String?.some(genre.name))
                        }
                    }
                    .frame(maxWidth: 320)

                    Stepper(value: $model.targetLength, in: 10...100, step: 5) {
                        Text("Target length: \(model.targetLength)")
                            .monospacedDigit()
                    }

                    Spacer()

                    Button {
                        model.generate(from: matchStore.result)
                    } label: {
                        Label("Generate", systemImage: "wand.and.stars")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.selectedGenre == nil)
                }

                DeviationSliderView(
                    value: $model.deviationProportion,
                    poolIsEmpty: matchStore.result?.deviationPool.isEmpty ?? true
                )
            }
            .padding(24)

            Divider()

            playlistContent

            if playback.isActive {
                Divider()
                PlayerBarView()
            }
        }
        .alert(
            "Playback problem",
            isPresented: Binding(
                get: { playback.errorMessage != nil },
                set: { if !$0 { playback.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(playback.errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var playlistContent: some View {
        if !model.hasGenerated {
            ContentUnavailableView(
                "Pick a genre and generate",
                systemImage: "music.note.list",
                description: Text("The genre list is built from the genres actually present in both libraries.")
            )
        } else if model.entries.isEmpty {
            ContentUnavailableView(
                "Nothing in this genre yet",
                systemImage: "waveform.slash",
                description: Text("Neither shared songs nor near matches exist in this genre. Try another genre or raise the discovery slider.")
            )
        } else {
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    sourceCount(.mutual, count: model.mutualCount)
                    sourceCount(.nearMatch, count: model.nearMatchCount)
                    sourceCount(.recommended, count: model.recommendedCount)
                    Spacer()
                    Button {
                        Task { await playback.play(entries: model.entries) }
                    } label: {
                        Label("Play all", systemImage: "play.fill")
                    }
                    .disabled(playback.isPreparing)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 10)

                List(Array(model.entries.enumerated()), id: \.element.id) { index, entry in
                    TrackRowView(entry: entry, index: index, ownerName: ownerName(for: entry)) {
                        Task { await playback.play(entries: model.entries, startingAt: index) }
                    }
                }
                .listStyle(.inset)
            }
        }
    }

    private func ownerName(for entry: PlaylistEntry) -> String? {
        guard let slot = entry.ownerSlot else { return nil }
        return profiles.first { $0.slot == slot }?.name
    }

    private func sourceCount(_ source: PlaylistEntry.Source, count: Int) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(source.badgeColor)
                .frame(width: 8, height: 8)
            Text("\(source.label): \(count)")
                .font(.callout)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}

extension PlaylistEntry.Source {
    var label: String {
        switch self {
        case .mutual: return "Mutual"
        case .nearMatch: return "Near-match"
        case .recommended: return "Recommended"
        }
    }

    var badgeColor: Color {
        switch self {
        case .mutual: return .green
        case .nearMatch: return .orange
        case .recommended: return .purple
        }
    }
}
