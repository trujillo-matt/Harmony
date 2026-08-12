import SwiftUI
import SwiftData
import AppKit

/// The staged sync sheet: account-switch interstitial → progress → summary
/// (with same-account warning) or failure.
struct SyncFlowSheet: View {
    @Environment(SyncCoordinator.self) private var syncCoordinator
    @Environment(MatchStore.self) private var matchStore
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Profile.slot) private var profiles: [Profile]

    var body: some View {
        VStack(spacing: 0) {
            switch syncCoordinator.phase {
            case .idle:
                EmptyView()
            case .interstitial:
                AccountSwitchInterstitial(onContinue: startSync)
            case .syncing(let stage, let detail):
                SyncProgressView(stage: stage, detail: detail)
            case .finished(let summary):
                SyncFinishedView(summary: summary)
            case .failed(let message):
                SyncFailedView(message: message, onRetry: startSync)
            }
        }
        .frame(width: 440)
        .padding(24)
        .interactiveDismissDisabled(isSyncing)
    }

    private var isSyncing: Bool {
        if case .syncing = syncCoordinator.phase { return true }
        return false
    }

    private func startSync() {
        let other = profiles.first { $0.id != syncCoordinator.activeProfile?.id }
        syncCoordinator.startSync(context: modelContext, otherProfile: other)
    }
}

private struct AccountSwitchInterstitial: View {
    @Environment(SyncCoordinator.self) private var syncCoordinator
    var onContinue: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.crop.circle.badge.checkmark")
                .font(.system(size: 44))
                .foregroundStyle(.tint)
            Text("Check the active Apple Account")
                .font(.title2.bold())
            Text("Apple Music data is read from whichever Apple Account is signed into the Music app on this Mac. Make sure **\(syncCoordinator.activeProfile?.name ?? "this person")** is the account currently signed in — Harmony can't switch accounts for you.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Button("Open Music to check") {
                if let url = URL(string: "music://") {
                    NSWorkspace.shared.open(url)
                }
            }

            HStack {
                Button("Cancel") { syncCoordinator.dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("The right account is signed in — start sync") { onContinue() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 8)
        }
    }
}

private struct SyncProgressView: View {
    var stage: SyncStage
    var detail: String

    var body: some View {
        VStack(spacing: 16) {
            ProgressView(value: stage.fractionComplete)
                .progressViewStyle(.linear)
            VStack(spacing: 4) {
                Text(stage.label)
                    .font(.headline)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Text("Fetching library, recently played (max 50), heavy rotation, and discovery candidates…")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 12)
    }
}

private struct SyncFinishedView: View {
    @Environment(SyncCoordinator.self) private var syncCoordinator
    @Environment(MatchStore.self) private var matchStore
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Profile.slot) private var profiles: [Profile]
    var summary: SyncSummary

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: summary.sameAccountSuspected ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 44))
                .foregroundStyle(summary.sameAccountSuspected ? .orange : .green)

            Text(summary.sameAccountSuspected ? "This looks like the same account" : "Snapshot saved")
                .font(.title2.bold())

            if summary.sameAccountSuspected {
                Text("This snapshot's library is nearly identical to the other profile's. Did you switch Apple Accounts in Music.app before syncing? You can keep it anyway, or discard it and re-sync after switching.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }

            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                GridRow {
                    Text("Library songs"); Text("\(summary.librarySongCount)").bold()
                }
                GridRow {
                    Text("Recently played"); Text("\(summary.recentlyPlayedCount)").bold()
                }
                GridRow {
                    Text("Heavy rotation"); Text("\(summary.heavyRotationCount)").bold()
                }
                GridRow {
                    Text("Discovery candidates"); Text("\(summary.recommendationCandidateCount)").bold()
                }
            }
            .font(.callout)

            ForEach(summary.warnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            HStack {
                if summary.sameAccountSuspected {
                    Button("Discard snapshot", role: .destructive) {
                        syncCoordinator.discardActiveSnapshot(context: modelContext)
                        matchStore.recompute(profiles: profiles)
                    }
                    Spacer()
                    Button("Keep anyway") { finish() }
                        .buttonStyle(.borderedProminent)
                } else {
                    Spacer()
                    Button("Done") { finish() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.top, 8)
        }
    }

    private func finish() {
        syncCoordinator.dismiss()
        matchStore.recompute(profiles: profiles)
    }
}

private struct SyncFailedView: View {
    @Environment(SyncCoordinator.self) private var syncCoordinator
    var message: String
    var onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "xmark.octagon.fill")
                .font(.system(size: 44))
                .foregroundStyle(.red)
            Text("Sync failed")
                .font(.title2.bold())
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Text("Any previous snapshot for this profile is untouched.")
                .font(.caption)
                .foregroundStyle(.tertiary)
            HStack {
                Button("Close") { syncCoordinator.dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Try again") { onRetry() }
                    .buttonStyle(.borderedProminent)
            }
            .padding(.top, 8)
        }
    }
}
