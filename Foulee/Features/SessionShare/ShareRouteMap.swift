import FouleeDesignSystem
import FouleeDomain
import MapKit
import SwiftUI

/// The map under a shared session's route (#1236): Apple Plans drawn on this
/// iPhone, framed like the session's detail, and each leg's line projected
/// onto it in its sport's colour.
///
/// A snapshot rather than a `Map`: `ImageRenderer` never loads map tiles.
struct ShareRouteMap {
    struct Stroke {
        let tint: Color
        let points: [CGPoint]
    }

    let image: UIImage
    let strokes: [Stroke]
    /// Where the pastilles go, with their number, as on the detail's map (#452).
    let kilometres: [(number: Int, point: CGPoint)]

    /// What asking Plans for a route's map gives.
    enum Snapshot {
        case drawn(ShareRouteMap)
        /// Nothing to frame: no route, or none left once its ends are hidden.
        case noRoute
        /// Plans could not draw it (offline, mostly).
        case unavailable
    }

    /// The map for `segments` at `size`. Without it, the picture draws the
    /// route alone.
    static func make(of segments: [RouteSegment], size: CGSize, hidingEnds: Bool = false) async -> Snapshot {
        let full = segments.map(\.coordinates)
        // The ends left out of the line, of the frame and of the pastilles alike (#1237, #1452).
        let segments = hidingEnds ? Self.hidingEnds(of: segments) : segments
        let coordinates = segments.flatMap(\.coordinates).map(\.locationCoordinate)
        guard coordinates.count > 1, let rect = RouteLine.rect(fitting: coordinates) else { return .noRoute }
        let options = MKMapSnapshotter.Options()
        options.mapRect = rect
        options.size = size
        options.scale = 3
        options.traitCollection = UITraitCollection(userInterfaceStyle: .light)
        options.pointOfInterestFilter = .excludingAll
        guard let snapshot = try? await MKMapSnapshotter(options: options).start() else { return .unavailable }
        let strokes = segments.map { segment in
            Stroke(tint: segment.activity.tint, points: segment.coordinates.map { snapshot.point(for: $0.locationCoordinate) })
        }
        let kilometres = kilometres(along: full, hidingEnds: hidingEnds).map {
            (number: $0.number, point: snapshot.point(for: $0.mark.coordinate.locationCoordinate))
        }
        return .drawn(ShareRouteMap(image: snapshot.image, strokes: strokes, kilometres: kilometres))
    }

    /// The kilometres the picture marks: those the detail's map shows, one in
    /// 2, 5, 10… of a long ride (`RouteMarks.shown`), without the ones the
    /// hidden ends cover.
    static func kilometres(along paths: [[Coordinate]], hidingEnds: Bool) -> [RouteMarks.Kilometre] {
        let shown = RouteMarks.shown(along: paths).kilometres
        return hidingEnds ? SharedRoute.hidingEnds(of: shown, along: paths) : shown
    }

    /// Each leg's stretches away from the route's start and finish, its sport kept.
    private static func hidingEnds(of segments: [RouteSegment]) -> [RouteSegment] {
        zip(segments, SharedRoute.hidingEnds(of: segments.map(\.coordinates))).flatMap { segment, stretches in
            stretches.filter { $0.count > 1 }.map { kept in
                var shown = segment
                shown.coordinates = kept
                return shown
            }
        }
    }
}
