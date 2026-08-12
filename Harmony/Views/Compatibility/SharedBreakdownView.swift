import SwiftUI

/// Shared artists and genres, with per-person library counts.
struct SharedBreakdownView: View {
    var result: MatchResult
    var names: (String, String)

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            breakdownColumn(
                title: "Shared artists",
                emptyText: "No artists in common yet.",
                items: Array(result.sharedArtists.prefix(15))
            )
            breakdownColumn(
                title: "Shared genres",
                emptyText: "No genres in common yet.",
                items: Array(result.sharedGenres.prefix(15))
            )
        }
    }

    private func breakdownColumn(title: String, emptyText: String, items: [SharedName]) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)
                if items.isEmpty {
                    Text(emptyText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 5) {
                        GridRow {
                            Text("")
                            Text(names.0).font(.caption).foregroundStyle(.secondary)
                            Text(names.1).font(.caption).foregroundStyle(.secondary)
                        }
                        ForEach(items) { item in
                            GridRow {
                                Text(item.name)
                                    .lineLimit(1)
                                Text("\(item.countA)")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                Text("\(item.countB)")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
