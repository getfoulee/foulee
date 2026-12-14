import FouleeDesignSystem
import SwiftUI

/// Circular progress ring with a gradient stroke and a centred label slot.
///
/// `progress` is clamped to `0...1`. Animates with an `.easeOut(0.6)` curve
/// so quick HealthKit updates feel snappy without jitter — or not at all with
/// « Réduire les animations ».
struct ProgressRing<Label: View>: View {
    var progress: Double
    var lineWidth: CGFloat = 12
    var gradient: LinearGradient = FouleeColor.accentGradient
    /// Adapts to the scheme: a fixed black track all but vanished on the dark
    /// background of the session screen (issue #408).
    var trackColor: Color = .primary.opacity(0.08)
    @ViewBuilder var label: () -> Label

    private var clamped: Double {
        min(max(progress, 0), 1)
    }

    var body: some View {
        ZStack {
            GoalRing(progress: clamped, lineWidth: lineWidth, arc: gradient, track: trackColor)
                .motionAnimation(.easeOut(duration: 0.6), value: clamped)
            label()
        }
    }
}
