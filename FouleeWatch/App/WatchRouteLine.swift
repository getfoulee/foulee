import FouleeDesignSystem
import MapKit
import SwiftUI

/// The route as drawn on every watch map — the live « Plan » page and the
/// recap (issues #312, #320) — in the design system's `RouteLine` (#1070),
/// the iPhone's own.
///
/// One line per leg, in its sport's colour. **Never the colour alone**: there
/// is no room for a legend on a 40 mm, so each change of sport is marked where
/// it happened, with the new sport's glyph. The marks say it; on a 40 mm the
/// words would cover the route, so only VoiceOver reads them.
struct WatchRouteLine: MapContent {
    let portions: [WatchRoutePortion]

    /// Something to draw; below that, the screens say why there is none.
    static func isDrawable(_ portions: [WatchRoutePortion]) -> Bool {
        !portions.isEmpty
    }

    /// Every point framed, with a margin (#320).
    static func camera(fitting portions: [WatchRoutePortion]) -> MapCameraPosition {
        RouteLine.camera(fitting: portions.flatMap(\.coordinates))
    }

    var body: some MapContent {
        RouteLine(
            strokes: portions.map { RouteLine.Stroke(id: $0.id, coordinates: $0.coordinates, tint: $0.activity.tint) },
            startLabel: String(localized: "Départ"),
            lineWidth: 4,
            startDiameter: 10,
            showsTitles: false,
            changes: portions.dropFirst().compactMap { portion in
                portion.coordinates.first.map {
                    RouteLine.Change(
                        id: portion.id,
                        coordinate: $0,
                        label: portion.activity.label,
                        icon: portion.activity.icon,
                        tint: portion.activity.tint
                    )
                }
            }
        )
    }
}
