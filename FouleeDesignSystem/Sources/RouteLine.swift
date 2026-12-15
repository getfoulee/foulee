import MapKit
import SwiftUI

/// A route as every map draws it, on the iPhone and on the watch (#1070): one
/// line per stretch in that stretch's colour, a start marker, and on request
/// the glyph of each change of sport where it happened.
public struct RouteLine: MapContent {
    /// One stretch of the route. `nonisolated`: plain data, built off the
    /// main actor.
    nonisolated public struct Stroke: Identifiable, Sendable {
        public var id: UUID
        public var coordinates: [CLLocationCoordinate2D]
        public var tint: Color

        public init(id: UUID, coordinates: [CLLocationCoordinate2D], tint: Color) {
            self.id = id
            self.coordinates = coordinates
            self.tint = tint
        }
    }

    /// A change of sport, marked with the new sport's glyph: never the colour
    /// alone, where there is no room for a legend.
    public struct Change: Identifiable {
        public var id: UUID
        public var coordinate: CLLocationCoordinate2D
        public var label: String
        public var icon: String
        public var tint: Color

        public init(id: UUID, coordinate: CLLocationCoordinate2D, label: String, icon: String, tint: Color) {
            self.id = id
            self.coordinate = coordinate
            self.label = label
            self.icon = icon
            self.tint = tint
        }
    }

    let strokes: [Stroke]
    /// The words of the start marker, from the app's own catalog.
    let startLabel: String
    var lineWidth: CGFloat
    /// The stroke a finger picked: drawn thicker, the others faded.
    var highlighted: UUID?
    var startDiameter: CGFloat
    /// Whether the markers' words show on the map; VoiceOver reads them either way.
    var showsTitles: Bool
    var changes: [Change]

    public init(
        strokes: [Stroke],
        startLabel: String,
        lineWidth: CGFloat = 5,
        highlighted: UUID? = nil,
        startDiameter: CGFloat = 14,
        showsTitles: Bool = true,
        changes: [Change] = []
    ) {
        self.strokes = strokes
        self.startLabel = startLabel
        self.lineWidth = lineWidth
        self.highlighted = highlighted
        self.startDiameter = startDiameter
        self.showsTitles = showsTitles
        self.changes = changes
    }

    public var body: some MapContent {
        ForEach(strokes) { stroke in
            MapPolyline(coordinates: stroke.coordinates)
                .stroke(
                    stroke.tint.opacity(highlighted.map { $0 == stroke.id ? 1 : 0.35 } ?? 1),
                    style: StrokeStyle(
                        lineWidth: highlighted == stroke.id ? lineWidth + 3 : lineWidth,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
        }
        if let start = strokes.first?.coordinates.first {
            Annotation(startLabel, coordinate: start) {
                Circle()
                    .fill(FouleeColor.success)
                    .frame(width: startDiameter, height: startDiameter)
                    .overlay(Circle().stroke(.white, lineWidth: 2))
            }
            .annotationTitles(showsTitles ? .automatic : .hidden)
        }
        ForEach(changes) { change in
            Annotation(change.label, coordinate: change.coordinate) {
                Image(systemName: change.icon)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 15, height: 15)
                    .background(change.tint, in: Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 1))
            }
            .annotationTitles(showsTitles ? .automatic : .hidden)
        }
    }

    /// A camera that frames every point, with a margin so the line does not
    /// touch the edges (#320).
    ///
    /// Explicit rather than `.automatic`: on a small map inside a scroll view,
    /// the automatic camera was measured to frame nothing — the whole route
    /// collapsed into a dot on an empty grid.
    public static func camera(fitting coordinates: [CLLocationCoordinate2D]) -> MapCameraPosition {
        rect(fitting: coordinates).map { .rect($0) } ?? .automatic
    }

    /// The map area that frames every point, as the detail and the shared
    /// image both show it (#1236); `nil` without a point.
    public static func rect(fitting coordinates: [CLLocationCoordinate2D]) -> MKMapRect? {
        let points = coordinates.map(MKMapPoint.init)
        guard let first = points.first else { return nil }
        var rect = MKMapRect(origin: first, size: MKMapSize(width: 0, height: 0))
        for point in points.dropFirst() {
            rect = rect.union(MKMapRect(origin: point, size: MKMapSize(width: 0, height: 0)))
        }
        // A quarter of the larger side on every edge, and never less than about
        // 150 m across, so a short walk is not drawn at street-sign scale.
        let side = max(rect.width, rect.height, 150 * MKMapPointsPerMeterAtLatitude(first.coordinate.latitude))
        return rect.insetBy(dx: -side / 4, dy: -side / 4)
    }
}
