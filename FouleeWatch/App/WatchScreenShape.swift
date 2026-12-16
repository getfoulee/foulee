import SwiftUI
import WatchKit

/// The outline of the watch's screen, for what is drawn along its edge: the
/// sport's border (#1177, #1285).
///
/// A fixed figure per screen rather than `ContainerRelativeShape`. That shape
/// resolves against whatever container the view sits in when it is laid out,
/// and a page of the session's paged `TabView` is not always laid out in the
/// window's rounded container: after a swipe away and back, the border was
/// drawn square, its corners cut off by the screen (#1285). The screen itself
/// never changes, so its corners are read once from its width.
enum WatchScreenShape {
    /// This watch's screen, a continuous rounded rectangle.
    static let outline = RoundedRectangle(
        cornerRadius: cornerRadius(forScreenWidth: WKInterfaceDevice.current().screenBounds.width),
        style: .continuous
    )

    /// The corner radius, in points, of the continuous rounded rectangle that
    /// follows a screen of this width without leaving it.
    ///
    /// Fitted on the Simulator's screen masks (`framebufferMask` of each
    /// device type): the smallest radius whose corner stays within half a
    /// point of the real outline. A width not in the list takes its
    /// nearest neighbour's, so a new size of watch gets a close corner rather
    /// than a square one.
    nonisolated static func cornerRadius(forScreenWidth width: CGFloat) -> CGFloat {
        let nearest = radii.min { abs($0.width - width) < abs($1.width - width) }
        return nearest?.radius ?? 0
    }

    /// Screen widths in points, and their corner radii.
    nonisolated private static let radii: [(width: CGFloat, radius: CGFloat)] = [
        (162, 27.5), // 40 mm: Series 4 to 6, SE
        (176, 37.5), // 41 mm: Series 7 to 9
        (184, 33), // 44 mm: Series 4 to 6, SE
        (187, 44.5), // 42 mm: Series 10 and later
        (198, 40.5), // 45 mm: Series 7 to 9
        (205, 54), // 49 mm: Ultra, Ultra 2
        (208, 50.5), // 46 mm: Series 10 and later
        (211, 57) // 49 mm: Ultra 3 and later
    ]
}
