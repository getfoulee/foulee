import FouleeDesignSystem
import SwiftUI
import WidgetKit

/// A goal ring drawn by the widgets: a track and a gradient arc from twelve
/// o'clock (#721), the design system's `RingArc` (#1069). The arc alone takes
/// the accent, so it is stroked here rather than in `GoalRing`.
///
/// In full colour the track is the Encre card's (#1421), as on the home's
/// goal tracks; on the Lock Screen and in the tinted modes, where the system
/// keeps only how light a colour is, the system grey, which stays visible.
///
/// Any progress at all shows at least a sliver, so a first step is visible.
struct WidgetRing: View {
    let progress: Double
    let lineWidth: CGFloat
    let gradient: LinearGradient
    /// Whether the arc takes the accent colour in the tinted and accented Home
    /// Screen modes (#601), where its own colour would turn white.
    var accentable = true

    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        ZStack {
            Circle().stroke(renderingMode == .fullColor ? FouleeColor.trackOnInk : FouleeColor.track, lineWidth: lineWidth)
            RingArc(progress: progress, minimumArc: 0.03)
                .stroke(gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .widgetAccentable(accentable)
        }
    }
}
