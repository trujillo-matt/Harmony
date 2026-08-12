import SwiftUI
import SwiftData

struct CompatibilityOverviewView: View {
    @Environment(MatchStore.self) private var matchStore
    @Query(sort: \Profile.slot) private var profiles: [Profile]

    var body: some View {
        Group {
            if let result = matchStore.result, let score = matchStore.score {
                content(result: result, score: score)
            } else {
                ContentUnavailableView(
                    "Sync both profiles first",
                    systemImage: "person.2.slash",
                    description: Text("Compatibility is computed from the two locally cached snapshots. Sync both people on the Profiles screen.")
                )
            }
        }
        .task {
            matchStore.recompute(profiles: profiles)
        }
    }

    private func content(result: MatchResult, score: CompatibilityScore) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Compatibility")
                    .font(.largeTitle.bold())

                HStack(alignment: .top, spacing: 24) {
                    scoreRing(score)
                    VStack(alignment: .leading, spacing: 10) {
                        tierRow(
                            color: .green,
                            title: "Mutual songs",
                            detail: "\(result.mutual.count) exact matches in both libraries"
                        )
                        tierRow(
                            color: .orange,
                            title: "Near matches",
                            detail: "\(result.nearMatches.count) songs one person knows in a shared artist/genre"
                        )
                        tierRow(
                            color: .purple,
                            title: "Discovery pool",
                            detail: "\(result.deviationPool.count) Apple-recommended tracks new to both"
                        )
                        Text("Libraries: \(names.0) \(result.librarySongCountA) songs · \(names.1) \(result.librarySongCountB) songs")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                    }
                    Spacer()
                }

                if result.mutual.isEmpty && result.sharedGenres.isEmpty {
                    GroupBox {
                        Label {
                            Text("No shared songs and no genre overlap. A playlist can still be built from near matches once any genre appears in both libraries — otherwise, try re-syncing after listening habits overlap a little more.")
                                .foregroundStyle(.secondary)
                        } icon: {
                            Image(systemName: "waveform.slash")
                        }
                        .padding(4)
                    }
                }

                SharedBreakdownView(result: result, names: names)
            }
            .padding(24)
            .frame(maxWidth: 860, alignment: .leading)
        }
    }

    private var names: (String, String) {
        let sorted = profiles.sorted { $0.slot < $1.slot }
        return (
            sorted.first?.name ?? "Person A",
            sorted.count > 1 ? sorted[1].name : "Person B"
        )
    }

    private func scoreRing(_ score: CompatibilityScore) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 14)
                Circle()
                    .trim(from: 0, to: CGFloat(score.value) / 100)
                    .stroke(scoreColor(score.value), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(score.value)")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("out of 100")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 150, height: 150)
            Text("70% mutual songs · 30% shared artist/genre taste")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    private func scoreColor(_ value: Int) -> Color {
        switch value {
        case 60...: return .green
        case 30..<60: return .orange
        default: return .red
        }
    }

    private func tierRow(color: Color, title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(color).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}
