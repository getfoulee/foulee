import CoreLocation
import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The duration, the screen's largest figure (#1418): DM Sans's tabular
/// figures, so « 9:59 », « 10:00 » and every second after keep their width,
/// and the colon its own.
///
/// Its own view, redrawn alone every second from the instant the clock
/// would have read zero (#1479): the iPhone's store no longer rewrites the
/// session each second, and the figures and the map stay put. The mirrored
/// screen draws the same clock from the wrist's start (#1590).
struct LiveClock: View {
    /// The instant the clock would have read zero; `nil` while it stands
    /// still.
    let basis: Date?
    /// The duration while paused, stopping or not yet started.
    let frozen: TimeInterval
    let scale: CGFloat

    @Dependency(\.date) private var date

    var body: some View {
        if let basis {
            TimelineView(.periodic(from: basis, by: 1)) { _ in
                clock(max(0, date.now.timeIntervalSince(basis)))
            }
        } else {
            clock(frozen)
        }
    }

    private func clock(_ elapsed: TimeInterval) -> some View {
        Text(elapsed.walkClockText)
            .kerning(-3)
            .scaledNumericFont(size: 96 * scale, weight: .bold)
            .foregroundStyle(FouleeColor.ink)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .padding(.horizontal, 20)
            // « 12:34 » alone is read as a time of day.
            .accessibilityLabel("Durée")
            .accessibilityValue(spokenDurationText(seconds: elapsed))
            // Its value changes every second: VoiceOver reads it when asked,
            // not at each change.
            .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Reads the phone's route in its own body (#1479): a GPS fix redraws the
/// map it feeds, not the whole screen. It hands over the route thinned for
/// a map, which `LiveRouteDrawing` keeps from one fix to the next.
struct LiveRouteReader<Content: View>: View {
    let store: ActiveSessionStore
    @ViewBuilder var content: ([CLLocationCoordinate2D]) -> Content

    @State private var drawing = LiveRouteDrawing()

    var body: some View {
        content(drawing.following(store.route))
    }
}

/// The route a live map draws, kept between two draws: a new fix is thinned
/// into it alone, where the whole outing was thinned again at each fix.
final class LiveRouteDrawing {
    private var route = FollowedRoute()

    /// The points to draw for `fixes`, the outing's route so far.
    func following(_ fixes: [Coordinate]) -> [CLLocationCoordinate2D] {
        route.follow(fixes)
        return route.coordinates
    }
}
