import SwiftUI
import MusicKit

/// Transport controls for the in-app preview player. Only rendered once
/// playback has started, so the shared system player isn't touched before.
struct PlayerBarView: View {
    @Environment(PlaybackService.self) private var playback
    @ObservedObject private var playerState = ApplicationMusicPlayer.shared.state
    @ObservedObject private var playerQueue = ApplicationMusicPlayer.shared.queue

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(playerQueue.currentEntry?.title ?? "Nothing playing")
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                if let subtitle = playerQueue.currentEntry?.subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 12) {
                Button {
                    Task { await playback.skipToPrevious() }
                } label: {
                    Image(systemName: "backward.fill")
                }
                Button {
                    Task { await playback.togglePlayPause() }
                } label: {
                    Image(systemName: playerState.playbackStatus == .playing ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .frame(width: 24)
                }
                Button {
                    Task { await playback.skipToNext() }
                } label: {
                    Image(systemName: "forward.fill")
                }
            }
            .buttonStyle(.plain)

            Button("Stop") {
                playback.stop()
            }
            .controlSize(.small)

            if playback.isPreparing {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .background(.bar)
    }
}
