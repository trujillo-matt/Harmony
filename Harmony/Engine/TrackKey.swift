import Foundation

/// Normalized identity for a track, used to match songs across two accounts
/// whose library item IDs are account-scoped and therefore never comparable.
///
/// Catalog IDs are matched separately by `MatchingEngine` when both sides have
/// one; `TrackKey` is the fallback identity based on normalized title + artist.
struct TrackKey: Hashable {
    let normalized: String

    init(title: String, artistName: String) {
        normalized = TrackKey.normalize(title) + "|" + TrackKey.normalize(artistName)
    }

    /// Lowercases, strips diacritics ("Beyoncé" -> "beyonce"), replaces
    /// punctuation with spaces, and collapses runs of whitespace, so that
    /// cosmetic metadata differences between two libraries don't break matching.
    static func normalize(_ string: String) -> String {
        let folded = string.folding(
            options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )
        let cleaned = folded.lowercased().map { character -> Character in
            (character.isLetter || character.isNumber || character.isWhitespace) ? character : " "
        }
        return String(cleaned)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }
}

/// A (normalized artist, lowercased genre) combination — the unit of Tier 2
/// taste overlap.
struct ArtistGenrePair: Hashable {
    let artist: String
    let genre: String

    init(artistName: String, genreName: String) {
        artist = TrackKey.normalize(artistName)
        genre = genreName.lowercased()
    }
}
