import Foundation
import Observation
import SwiftData

/// Drives the sign-in/sync sheet: account-switch interstitial, staged
/// progress, completion summary, and the same-account warning.
@MainActor
@Observable
final class SyncCoordinator {
    enum Phase: Equatable {
        case idle
        case interstitial
        case syncing(stage: SyncStage, detail: String)
        case finished(SyncSummary)
        case failed(String)

        static func == (lhs: Phase, rhs: Phase) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle), (.interstitial, .interstitial),
                 (.finished, .finished), (.failed, .failed):
                return true
            case let (.syncing(stageL, detailL), .syncing(stageR, detailR)):
                return stageL == stageR && detailL == detailR
            default:
                return false
            }
        }
    }

    var phase: Phase = .idle
    private(set) var activeProfile: Profile?

    var isSheetPresented: Bool {
        get { phase != .idle }
        set { if !newValue { dismiss() } }
    }

    func begin(profile: Profile) {
        activeProfile = profile
        phase = .interstitial
    }

    func dismiss() {
        phase = .idle
        activeProfile = nil
    }

    func startSync(context: ModelContext, otherProfile: Profile?) {
        guard let profile = activeProfile else { return }
        phase = .syncing(stage: .library, detail: "Requesting Apple Music access…")
        Task {
            do {
                let summary = try await SnapshotService.sync(
                    profile: profile,
                    otherProfile: otherProfile,
                    context: context
                ) { [weak self] stage, detail in
                    self?.phase = .syncing(stage: stage, detail: detail)
                }
                phase = .finished(summary)
            } catch {
                // Record a failed attempt's subscription problem on the
                // profile's meta only if there is no usable snapshot to keep.
                phase = .failed(error.localizedDescription)
            }
        }
    }

    /// The same-account warning was right — throw the fresh snapshot away.
    func discardActiveSnapshot(context: ModelContext) {
        guard let profile = activeProfile else { return }
        SnapshotService.discardSnapshot(of: profile, context: context)
        dismiss()
    }
}
