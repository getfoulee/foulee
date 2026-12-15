import SwiftUI

/// The colour of each heart-rate zone on the watch's live curve (#1178,
/// maquette `docs/design/seance-montre`, « Couleurs des zones »). Neither the
/// walk's cyan nor the run's orange, which the border already speaks in; and
/// never the colour alone: the curve names its zone, « Z4 ».
nonisolated public enum HeartRateZonePalette {
    /// Z1 to Z5, in order.
    public static let zones: [Color] = [
        Color(red: 0x7D / 255, green: 0x7A / 255, blue: 0xFF / 255),
        Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255),
        Color(red: 0xFF / 255, green: 0xD6 / 255, blue: 0x0A / 255),
        Color(red: 0xFF / 255, green: 0x6B / 255, blue: 0x35 / 255),
        Color(red: 0xFF / 255, green: 0x2D / 255, blue: 0x55 / 255)
    ]

    /// The bands behind a curve with no zones yet.
    public static let unknown = Color.gray

    /// The colour of zone `number` (1 to 5); grey for any other.
    public static func color(of number: Int?) -> Color {
        guard let number, zones.indices.contains(number - 1) else { return unknown }
        return zones[number - 1]
    }
}
