import FouleeDomain
import SwiftUI

/// The colour of a forecast's symbol (#1310): warm when the sun shows, blue
/// when something falls, grey otherwise. Its symbol is the kit's
/// `WeatherSky.glyph`.
extension WeatherSky {
    public var tint: Color {
        if isSunny { return FouleeColor.warning }
        if isWet { return ReadablePalette.blueText }
        return FouleeColor.secondaryText
    }
}
