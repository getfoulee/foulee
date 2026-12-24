import FouleeDesignSystem
import FouleeDomain
import MapKit
import SwiftUI

/// Sheet that draws the path walked so far as a polyline over a map. Shows a
/// friendly empty state until enough fixes have come in to draw a line.
///
/// One line per stretch, in that stretch's colour: a single stroke for the
/// phone's own walk, one per portion for an outing mirrored from the wrist
/// (issue #334).
struct SessionRouteMapView: View {
    let strokes: [RouteLine.Stroke]
    var changes: [RouteLine.Change] = []
    var onClose: () -> Void

    init(route: [Coordinate], onClose: @escaping () -> Void) {
        self.strokes = SessionRouteMap.strokes(route: route)
        self.onClose = onClose
    }

    init(strokes: [RouteLine.Stroke], changes: [RouteLine.Change], onClose: @escaping () -> Void) {
        self.strokes = strokes
        self.changes = changes
        self.onClose = onClose
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            SessionRouteMap(strokes: strokes, changes: changes, isFullBleed: true)
            SheetCloseButton(accessibilityLabel: "Fermer la carte", action: onClose)
        }
    }
}

/// The route itself, or a friendly wait until there is a line to draw: the
/// sheet's content, and the map beside the figures on a screen wider than
/// tall (#662).
struct SessionRouteMap: View {
    let strokes: [RouteLine.Stroke]
    /// Each change of sport on a route mirrored from the wrist (#1338).
    var changes: [RouteLine.Change] = []
    /// The map runs under the bars and the screen's margins; the wait stays
    /// in the safe area, clear of the camera and the hinge (#663).
    var isFullBleed = false

    /// The live route is a single stroke; its identity never changes.
    private static let strokeID = UUID()

    /// The phone's own walk: one stroke, in the accent colour — the phone
    /// cannot tell a walk from a run while it records (issue #246). Thinned
    /// as a mirrored route is (#1479): an hour's thousands of fixes draw no
    /// better than one every ten metres, and cost a polyline each time.
    static func strokes(route: [Coordinate], tint: Color = FouleeColor.accentMid) -> [RouteLine.Stroke] {
        let points = MirroredRoutePortion.thinning([(activity: .walking, points: route.map(\.locationCoordinate))])
            .first?.coordinates ?? []
        return [RouteLine.Stroke(id: strokeID, coordinates: points.map(\.locationCoordinate), tint: tint)]
    }

    private var isDrawable: Bool {
        strokes.contains { $0.coordinates.count >= 2 }
    }

    var body: some View {
        if isDrawable {
            map
                .ignoresSafeArea(edges: isFullBleed ? .all : [])
        } else {
            emptyState
        }
    }

    /// Framed on the route by hand: the automatic camera frames nothing on a
    /// small map inside a scroll view (see `RouteLine.camera(fitting:)`).
    @State private var position: MapCameraPosition = .automatic

    /// What the camera follows: how many points the route has, and where
    /// its last one is.
    private var extent: [Double] {
        let last = strokes.last?.coordinates.last
        return [Double(strokes.reduce(0) { $0 + $1.coordinates.count }), last?.latitude ?? 0, last?.longitude ?? 0]
    }

    /// Follows the route as it grows, until the map is moved by hand: from
    /// then on the camera is the user's.
    private func frame() {
        guard !position.positionedByUser else { return }
        position = RouteLine.camera(fitting: strokes.flatMap(\.coordinates))
    }

    private var map: some View {
        Map(position: $position) {
            RouteLine(strokes: strokes, startLabel: String(localized: "Départ"), changes: changes)
            if let last = strokes.last?.coordinates.last {
                Annotation("Position", coordinate: last) {
                    // Neutral glyph (#222): the map is drawn from a route, and
                    // nothing here knows whether it was walked or run.
                    Image(systemName: FouleeIcon.mixedCardio)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(FouleeColor.onAccent)
                        .padding(8)
                        .background(FouleeColor.accentGradient, in: Circle())
                        .shadow(color: FouleeColor.accentMid.opacity(0.4), radius: 6, y: 3)
                }
            }
        }
        .onChange(of: extent, initial: true, frame)
    }

    private var emptyState: some View {
        ZStack {
            SheetBackground()
            VStack(spacing: 12) {
                Image(systemName: FouleeIcon.location)
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(FouleeColor.accentMid)
                Text("Parcours en attente")
                    .font(FouleeFont.title3)
                Text("Ton parcours apparaîtra ici dès les premiers points GPS.")
                    .font(FouleeFont.callout)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
        }
    }
}

#Preview("Route") {
    SessionRouteMapView(
        route: [
            Coordinate(latitude: 48.8634, longitude: 2.3270),
            Coordinate(latitude: 48.8638, longitude: 2.3285),
            Coordinate(latitude: 48.8641, longitude: 2.3301),
            Coordinate(latitude: 48.8647, longitude: 2.3318)
        ],
        onClose: {}
    )
}

#Preview("Empty") {
    SessionRouteMapView(route: [], onClose: {})
}
