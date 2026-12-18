import SwiftUI

/// The small title over a section (#1339): semibold capitals, spaced, in grey
/// or in the colour of what follows (« STATISTIQUES », « JOURS D'AFFILÉE »,
/// the sport over a live outing). `SheetHeader` opens a sheet with it.
///
/// The iPhone draws it at the footnote size; the watch at its own caption
/// size, spaced a little less on its narrow screen.
private struct SectionEyebrow: ViewModifier {
    /// `nil` on the iPhone: the footnote style.
    let wristSize: CGFloat?
    let tint: Color?

    func body(content: Content) -> some View {
        styled(content)
            .textCase(.uppercase)
            .tracking(wristSize == nil ? 1.2 : 0.6)
            .foregroundStyle(tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.secondary))
    }

    @ViewBuilder private func styled(_ content: Content) -> some View {
        if let wristSize {
            content.scaledSystemFont(size: wristSize, weight: .semibold)
        } else {
            content.font(FouleeFont.footnote.weight(.semibold))
        }
    }
}

extension View {
    /// The small title over a section, on the iPhone.
    /// - Parameter tint: the colour of what follows; grey by default.
    public func sectionEyebrow(tint: Color? = nil) -> some View {
        modifier(SectionEyebrow(wristSize: nil, tint: tint))
    }

    /// The small title over a section, on the watch, at its caption `size`.
    public func sectionEyebrow(wristSize: CGFloat, tint: Color? = nil) -> some View {
        modifier(SectionEyebrow(wristSize: wristSize, tint: tint))
    }
}
