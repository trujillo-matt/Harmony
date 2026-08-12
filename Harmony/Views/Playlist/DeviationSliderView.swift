import SwiftUI

/// The "discovery" slider. Labeled explicitly so it's clear these tracks are
/// Apple-recommended additions, not shared listening history.
struct DeviationSliderView: View {
    @Binding var value: Double
    var poolIsEmpty: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Discovery — Apple Music recommendations", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                Text(value, format: .percent.precision(.fractionLength(0)))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Slider(value: $value, in: 0...PlaylistConfig.deviationCap, step: 0.05) {
                Text("Discovery")
            } minimumValueLabel: {
                Text("0%")
                    .font(.caption)
            } maximumValueLabel: {
                Text("30%")
                    .font(.caption)
            }
            .labelsHidden()
            .disabled(poolIsEmpty)

            Text(
                poolIsEmpty
                    ? "No genre-fitting recommendation candidates were captured during sync, so discovery is unavailable."
                    : "Adds up to this share of tracks from Apple Music's personalized recommendations. These are AI-suggested, genre-fitting additions — they are not part of either person's listening history."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 560, alignment: .leading)
    }
}

#Preview {
    DeviationSliderView(value: .constant(0.15), poolIsEmpty: false)
        .padding()
}
