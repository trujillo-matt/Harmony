import Foundation
import MusicKit

enum MusicAuthError: LocalizedError {
    case notAuthorized
    case subscriptionInactive

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Harmony wasn't granted access to Apple Music. Allow access in System Settings › Privacy & Security › Media & Apple Music, then try again."
        case .subscriptionInactive:
            return "The Apple Music subscription for the account currently signed into Music.app is inactive or expired. Library and personalization data can't be fetched until it's renewed — any previously cached snapshot remains usable."
        }
    }
}

enum MusicAuthService {
    /// Requests MusicKit authorization and verifies the *currently active*
    /// system Apple Music account has a working subscription.
    ///
    /// Note: MusicKit has no per-app sign-in — it always uses the Apple
    /// Account active in Music.app / Media & Purchases. Switching people is a
    /// manual step in Music.app; this app can only guide it.
    static func preflight() async throws {
        let status = await MusicAuthorization.request()
        guard status == .authorized else {
            throw MusicAuthError.notAuthorized
        }
        let subscription = try await MusicSubscription.current
        guard subscription.canPlayCatalogContent else {
            throw MusicAuthError.subscriptionInactive
        }
    }
}
