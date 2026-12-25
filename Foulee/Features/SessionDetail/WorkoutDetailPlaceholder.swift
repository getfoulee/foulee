import FouleeDesignSystem
import SwiftUI

/// Where the map or the heart rate will land in a session's detail (#913):
/// the card's place, kept while Santé is read, silent for VoiceOver.
struct WorkoutDetailPlaceholder: View {
    let height: CGFloat

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity, minHeight: height)
            .fouleeGlass()
            .accessibilityHidden(true)
    }
}
