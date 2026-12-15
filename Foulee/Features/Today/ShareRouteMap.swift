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
    /// Where each kilometre's pastille goes, as on the detail's map (#452).
    let kilometres: [CGPoint]

    /// The map for `segments` at `size`, or `nil` without a route or when Plans
    /// cannot draw it (offline): the picture then draws the route alone.
    static func make(of segments: [RouteSegment], size: CGSize, hidingEnds: Bool = false) async -> ShareRouteMap? {
        let full = segments.map(\.coordinates)
        let pastilles = hidingEnds ? SharedRoute.visibleKilometres(of: full) : Int.max
        // The ends left out of the line and of the frame alike (#1237).
        let segments = hidingEnds ? Self.hidingEnds(of: segments) : segments
        let coordinates = segments.flatMap(\.coordinates).map(\.locationCoordinate)
        guard coordinates.count > 1, let rect = RouteLine.rect(fitting: coordinates) else { return nil }
        let options = MKMapSnapshotter.Options()
        options.mapRect = rect
        options.size = size
        options.scale = 3
        options.traitCollection = UITraitCollection(userInterfaceStyle: .light)
        options.pointOfInterestFilter = .excludingAll
        guard let snapshot = try? await MKMapSnapshotter(options: options).start() else { return nil }
        let strokes = segments.map { segment in
            Stroke(tint: segment.activity.tint, points: segment.coordinates.map { snapshot.point(for: $0.locationCoordinate) })
        }
        let kilometres = RouteMarks.kilometres(along: full).prefix(pastilles).map {
            snapshot.point(for: $0.coordinate.locationCoordinate)
        }
        return ShareRouteMap(image: snapshot.image, strokes: strokes, kilometres: Array(kilometres))
    }

    /// Each leg without the route's first and last 200 m, its sport kept.
    private static func hidingEnds(of segments: [RouteSegment]) -> [RouteSegment] {
        zip(segments, SharedRoute.hidingEnds(of: segments.map(\.coordinates))).compactMap { segment, kept in
            var shown = segment
            shown.coordinates = kept
            return kept.count > 1 ? shown : nil
        }
    }
}
