import SwiftUI

public extension View {
    /// Foulée's card surface: the system's Liquid Glass in a rounded
    /// rectangle (#733). The system draws the material, its edge and its
    /// shading, and adapts them to the color scheme, « Réduire la
    /// transparence » and « Augmenter le contraste ».
    ///
    /// `tint` colors the glass itself, faintly: a fill behind the card would
    /// be hidden by it.
    func fouleeGlass(cornerRadius: CGFloat = FouleeRadius.card, tint: Color? = nil) -> some View {
        glassEffect(.regular.tint(tint?.opacity(0.12)), in: .rect(cornerRadius: cornerRadius))
    }
}

/// Groups the glass cards of one screen so the system samples their
/// backdrop once and renders them together (#733). A spacing of zero keeps
/// neighbouring cards apart: they never melt into one another.
public struct FouleeGlassGroup<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        GlassEffectContainer(spacing: 0) {
            content
        }
    }
}
