import FouleeDesignSystem
import SwiftUI

extension View {
    /// The goal's card (#1410): Encre in every mode, at the hero's radius, the
    /// text on it in the dark-mode shades of the palette.
    func inkCard(padding: CGFloat = 22) -> some View {
        environment(\.colorScheme, .dark)
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FouleeColor.inkSurface, in: RoundedRectangle(cornerRadius: FouleeRadius.hero, style: .continuous))
    }
}
