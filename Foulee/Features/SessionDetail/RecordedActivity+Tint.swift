import FouleeDesignSystem
import FouleeDomain
import SwiftUI

extension RecordedActivity {
    /// This activity's colour, from the table every surface shares (#318):
    /// its sport's, neutral for a type Foulée cannot name.
    var tint: Color {
        SessionActivity(rawValue: rawValue)?.tint ?? ActivityPalette.neutral
    }

    /// The same colour on text, a portion's name (#1337).
    var labelTint: Color {
        SessionActivity(rawValue: rawValue)?.labelTint ?? ActivityPalette.neutral
    }
}
