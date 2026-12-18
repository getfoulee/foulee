import FouleeDesignSystem
import SwiftUI

/// A share of a whole as a filled capsule on a grey track: the streak toward
/// its record (#445), a heart-rate zone's part of a session (#1056). The
/// figure beside it says the same thing to VoiceOver, so the capsule is
/// hidden from it.
struct ProgressCapsule<Fill: ShapeStyle>: View {
    /// 0…1.
    var progress: Double
    var fill: Fill

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(FouleeColor.track)
                Capsule()
                    .fill(fill)
                    .frame(width: proxy.size.width * min(max(progress, 0), 1))
            }
        }
        .accessibilityHidden(true)
    }
}
