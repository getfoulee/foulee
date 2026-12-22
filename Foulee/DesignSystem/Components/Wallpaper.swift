import FouleeDesignSystem
import SwiftUI

/// The backdrop the glass surfaces sit over: the background of the redesign
/// (#1409), Ivoire in light mode and a night deeper than Encre in dark mode.
/// It replaces the blurred blobs of the first identity, pastel or purple.
struct Wallpaper: View {
    var body: some View {
        FouleeColor.background
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}
