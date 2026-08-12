import SwiftUI

struct TrackRowView: View {
    var entry: PlaylistEntry
    var index: Int
    var ownerName: String?
    var onPlay: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            artwork

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.track.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text(entry.track.artistName)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            sourceBadge

            if let duration = entry.track.durationSeconds {
                Text(Duration.seconds(duration).formatted(.time(pattern: .minuteSecond)))
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 44, alignment: .trailing)
            }

            if entry.track.catalogID != nil {
                Button(action: onPlay) {
                    Image(systemName: "play.circle")
                        .font(.title3)
                }
                .buttonStyle(.plain)
                .help("Preview from here")
            } else {
                Image(systemName: "play.slash")
                    .font(.title3)
                    .foregroundStyle(.tertiary)
                    .help("No Apple Music catalog ID — can't preview in-app")
            }
        }
        .padding(.vertical, 4)
    }

    private var artwork: some View {
        Group {
            if let urlString = entry.track.artworkURL, let url = URL(string: urlString) {
                AsyncImage(url: url) { image in
                    image.resizable()
                } placeholder: {
                    placeholderArt
                }
            } else {
                placeholderArt
            }
        }
        .frame(width: 36, height: 36)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private var placeholderArt: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(Color.secondary.opacity(0.15))
            .overlay {
                Image(systemName: "music.note")
                    .foregroundStyle(.secondary)
            }
    }

    private var sourceBadge: some View {
        Text(entry.source.label)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(entry.source.badgeColor.opacity(0.18), in: Capsule())
            .foregroundStyle(entry.source.badgeColor)
            .help(badgeHelp)
    }

    private var badgeHelp: String {
        switch entry.source {
        case .mutual:
            return "In both libraries"
        case .nearMatch:
            return ownerName.map { "From \($0)'s library — shared artist and genre" }
                ?? "In one library, in a shared artist/genre"
        case .recommended:
            return "Apple Music recommendation — not from either person's listening history"
        }
    }
}
