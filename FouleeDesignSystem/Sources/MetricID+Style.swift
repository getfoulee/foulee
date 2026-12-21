import FouleeDomain
import SwiftUI

/// Each metric's colour, in one place (issue #366): the home's tiles, the
/// stats screen and the Bilan's comparison draw a metric in the colour of its
/// ring — steps in Lilas like the outer ring, minutes in Piste like the inner
/// one —
/// so a number reads as the ring it fills. Its symbol is the kit's
/// `MetricID.glyph`, which every target reads.
extension MetricID {
    /// From `MetricPalette`, which the watch shares (#372).
    public var tint: Color {
        switch self {
        case .steps: MetricPalette.steps
        case .minutes: MetricPalette.minutes
        case .distance: MetricPalette.distance
        case .calories: MetricPalette.calories
        }
    }

    /// The same colour on small text — a tile's label (issue #658): deeper
    /// in light mode, where `tint` falls under the 4.5:1 text needs.
    public var labelTint: Color {
        switch self {
        case .steps: ReadablePalette.purpleText
        case .minutes: FouleeColor.minutesText
        case .distance: ReadablePalette.blueText
        case .calories: ReadablePalette.orangeText
        }
    }

    /// On a surface that is always dark, the widgets' `FouleeColor.nightGradient`
    /// (#725): the bright shade, which `tint` keeps for dark mode alone.
    public var brightTint: Color {
        switch self {
        case .steps: FouleeColor.lilasBright
        case .minutes: FouleeColor.minutesBright
        case .distance: MetricPalette.distance
        case .calories: ReadablePalette.brightOrange
        }
    }
}
