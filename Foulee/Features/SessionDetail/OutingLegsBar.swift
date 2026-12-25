import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// An outing's portions as one bar, on the home's last outing and in the
/// Bilan's list: each as long as its time, in its sport's colour, with its
/// sport's glyph inside (#1338). Never the colour alone: in grey, or to an
/// eye that mixes the two colours, the glyph still says which portion is
/// which. A single sport fills the bar.
///
/// Every portion gets at least the room for its glyph, the rest of the width
/// shared by time: a two-minute transition stays readable beside an hour's
/// run.
struct OutingLegsBar: View {
    let workout: WorkoutSummary

    /// Grows with the text, so the glyph inside does too.
    @ScaledMetric(relativeTo: .caption2) private var height: CGFloat = 14
    private let spacing: CGFloat = 2

    private var legs: [WorkoutSummary] { workout.legs.isEmpty ? [workout] : workout.legs }

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: spacing) {
                ForEach(Array(legs.enumerated()), id: \.offset) { _, leg in
                    Capsule()
                        .fill(leg.activity.tint)
                        .overlay {
                            Image(systemName: leg.activity.icon)
                                .font(.system(size: height * 0.6, weight: .bold))
                                // White on the light mode's deep colours,
                                // black on the dark mode's bright ones; the
                                // system's own, not `.background`, which a
                                // glass card turns into its own see-through.
                                .foregroundStyle(Color(.systemBackground))
                        }
                        .frame(width: width(of: leg, in: proxy.size.width))
                }
            }
        }
        .frame(height: height)
        // The card around it says the sports in words.
        .accessibilityHidden(true)
    }

    private func width(of leg: WorkoutSummary, in available: CGFloat) -> CGFloat {
        let total = max(legs.reduce(0) { $0 + $1.durationSeconds }, 1)
        let shared = max(0, available - spacing * CGFloat(legs.count - 1) - height * CGFloat(legs.count))
        return height + shared * leg.durationSeconds / total
    }
}
