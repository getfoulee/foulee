import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The two lines under the home's ring (#1309): « ● 8 240 pas » in the outer
/// ring's colour, « ● 42 min » in the inner one's — the same key the « Ta
/// journée » widget draws, so a first look tells which ring is which.
///
/// Silent to VoiceOver: the ring it sits under reads both figures with their
/// goals, and the pair is one element with it.
struct TodayRingLegend: View {
    var steps: Int
    var minutes: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            row(.steps, "\(steps.groupedText()) pas")
            row(.minutes, "\(minutes) min")
        }
        .font(FouleeFont.footnote.weight(.semibold).monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private func row(_ metric: MetricID, _ text: LocalizedStringResource) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(metric.tint)
                .frame(width: 8, height: 8)
            Text(text)
        }
    }
}
