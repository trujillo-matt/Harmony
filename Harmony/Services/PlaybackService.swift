import Foundation
import MusicKit
import Observation

/// Wraps `ApplicationMusicPlayer` for in-app preview playback of generated
/// playlists. Only tracks with a catalog ID are playable; playback runs under
/// whichever Apple Music account is currently active on this Mac.
@MainActor
@Observable
final class PlaybackService {
    private(set) var isActive = false
    private(set) var isPreparing = false
    var errorMessage: String?

    // Computed so nothing touches the shared player until playback is used.
    private var player: ApplicationMusicPlayer { ApplicationMusicPlayer.shared }

    func play(entries: [PlaylistEntry], startingAt startIndex: Int = 0) async {
        errorMessage = nil
        let playable = entries.compactMap { entry -> (id: String, entry: PlaylistEntry)? in
            guard let catalogID = entry.track.catalogID else { return nil }
            return (catalogID, entry)
        }
        guard !playable.isEmpty else {
            errorMessage = "None of these tracks carry an Apple Music catalog ID, so they can't be previewed in-app."
            return
        }

        isPreparing = true
        defer { isPreparing = false }
        do {
            var fetched: [String: Song] = [:]
            for chunk in playable.map(\.id).chunked(into: 25) {
                let request = MusicCatalogResourceRequest<Song>(
                    matching: \.id,
                    memberOf: chunk.map { MusicItemID($0) }
                )
                let response = try await request.response()
                for song in response.items {
                    fetched[song.id.rawValue] = song
                }
            }
            let songs = playable.compactMap { fetched[$0.id] }
            guard !songs.isEmpty else {
                errorMessage = "These tracks couldn't be found in the Apple Music catalog."
                return
            }

            // Start at the first playable track at or after the tapped row.
            let requestedID = entries.indices.contains(startIndex) ? entries[startIndex].track.catalogID : nil
            let startSong = requestedID.flatMap { id in songs.first { $0.id.rawValue == id } }

            player.queue = ApplicationMusicPlayer.Queue(for: songs, startingAt: startSong ?? songs.first)
            try await player.play()
            isActive = true
        } catch {
            errorMessage = "Playback failed: \(error.localizedDescription)"
        }
    }

    func togglePlayPause() async {
        do {
            if player.state.playbackStatus == .playing {
                player.pause()
            } else {
                try await player.play()
            }
        } catch {
            errorMessage = "Playback failed: \(error.localizedDescription)"
        }
    }

    func skipToNext() async {
        do {
            try await player.skipToNextEntry()
        } catch {
            errorMessage = "Couldn't skip: \(error.localizedDescription)"
        }
    }

    func skipToPrevious() async {
        do {
            try await player.skipToPreviousEntry()
        } catch {
            errorMessage = "Couldn't go back: \(error.localizedDescription)"
        }
    }

    func stop() {
        player.stop()
        isActive = false
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
