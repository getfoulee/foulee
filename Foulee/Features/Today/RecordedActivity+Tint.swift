import FouleeDesignSystem
import FouleeDomain
import SwiftUI

extension RecordedActivity {
    /// This activity's colour, from the table every surface shares (#318):
    /// its sport's, neutral for a type Foulée cannot name.
    var tint: Color {
        SessionActivity(rawValue: rawValue)?.tint ?? ActivityPalette.neutral
    }
}
