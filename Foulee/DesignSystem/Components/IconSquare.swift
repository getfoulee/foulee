import FouleeDesignSystem
import SwiftUI

/// The coloured square behind a row's icon: a white glyph on the row's tint,
/// 32 pt wide, at the `icon` radius. A line of Réglages, a routine, a gym.
/// Decorative: the row's text names what it is.
struct IconSquare: View {
    var systemImage: String
    var tint: Color

    var body: some View {
        Image(systemName: systemImage)
            .scaledSystemFont(size: 16, weight: .semibold)
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(tint.gradient, in: RoundedRectangle(cornerRadius: FouleeRadius.icon, style: .continuous))
            .accessibilityHidden(true)
    }
}
