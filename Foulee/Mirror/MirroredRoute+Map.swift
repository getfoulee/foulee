import FouleeDesignSystem
import FouleeDomain
import MapKit
import SwiftUI

extension MirroredRoutePortion {
    /// The mirrored route as the phone's map draws it: one stroke per portion,
    /// in its sport's colour (issue #334).
    ///
    /// Identities derived from the position, not drawn at random: the route is
    /// resent whole at every wake, and a stroke that changed identity each time
    /// would be torn down and redrawn instead of simply growing.
    static func strokes(_ portions: [MirroredRoutePortion]) -> [RouteLine.Stroke] {
        portions.enumerated().map { index, portion in
            RouteLine.Stroke(
                id: strokeID(at: index),
                coordinates: portion.coordinates.map(\.locationCoordinate),
                tint: portion.activity.tint
            )
        }
    }

    /// Each change of sport, marked where it happened with the new sport's
    /// glyph, as on the watch (#1338): the colour is never the only thing
    /// saying which portion was which.
    static func changes(_ portions: [MirroredRoutePortion]) -> [RouteLine.Change] {
        Array(portions.enumerated()).dropFirst().compactMap { index, portion in
            guard let start = portion.coordinates.first else { return nil }
            return RouteLine.Change(
                id: strokeID(at: index),
                coordinate: start.locationCoordinate,
                label: portion.activity.label,
                icon: portion.activity.icon,
                tint: portion.activity.tint
            )
        }
    }

    static func strokeID(at index: Int) -> UUID {
        UUID(uuid: (
            0, 0, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0,
            UInt8(truncatingIfNeeded: index >> 8),
            UInt8(truncatingIfNeeded: index)
        ))
    }
}
