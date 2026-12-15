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
    static func make(of segments: [RouteSegment], size: CGSize) async -> ShareRouteMap? {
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
        let kilometres = RouteMarks.kilometres(along: segments.map(\.coordinates)).map {
            snapshot.point(for: $0.coordinate.locationCoordinate)
        }
        return ShareRouteMap(image: snapshot.image, strokes: strokes, kilometres: kilometres)
    }
}
