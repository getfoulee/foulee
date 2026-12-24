import SwiftUI

/// The small title over a section (#1339): semibold capitals, spaced, in grey
/// or in the colour of what follows (« STATISTIQUES », « JOURS D'AFFILÉE »,
/// the sport over a live outing). `SheetHeader` opens a sheet with it.
///
/// The iPhone draws it at the footnote size; the watch at its own caption
/// size, spaced a little less on its narrow screen.
///
/// On the iPhone it is a heading for VoiceOver, so the « Titres » rotor
/// stops at every section. The watch's also dresses lines that are no title
/// (« COURSE · 12:40 » over a live session): there the caller says which
/// ones are headings.
private struct SectionEyebrow: ViewModifier {
    /// `nil` on the iPhone: the footnote style.
    let wristSize: CGFloat?
    let tint: Color?
    let isHeader: Bool

    func body(content: Content) -> some View {
        styled(content)
            .textCase(.uppercase)
            .tracking(wristSize == nil ? 1.2 : 0.6)
            .foregroundStyle(tint.map(AnyShapeStyle.init) ?? FouleeColor.quietText)
            .accessibilityAddTraits(isHeader ? .isHeader : [])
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
    /// - Parameters:
    ///   - tint: the colour of what follows; grey by default.
    ///   - isHeader: `false` where it is the line over a title that is the
    ///     heading itself, or part of a control.
    public func sectionEyebrow(tint: Color? = nil, isHeader: Bool = true) -> some View {
        modifier(SectionEyebrow(wristSize: nil, tint: tint, isHeader: isHeader))
    }

    /// The small title over a section, on the watch, at its caption `size`.
    /// Not a heading by itself: add the trait where it is one.
    public func sectionEyebrow(wristSize: CGFloat, tint: Color? = nil) -> some View {
        modifier(SectionEyebrow(wristSize: wristSize, tint: tint, isHeader: false))
    }
}
