import FouleeDesignSystem
import SwiftUI

/// Figures in a row, each over its caption and aligned on the leading edge
/// (#1416, #1420): the Bilan's totals, a session's figures under its banner.
/// One under the other at the accessibility sizes, where a third of the width
/// cut the figures past reading.
///
/// The row shares one size (#1459): every figure at the same style, side by
/// side in equal columns while the widest fits its column, else two to a row,
/// rather than each figure shrinking on its own, which made one look bigger
/// than its neighbours for no reason. A layout rather than `ViewThatFits`,
/// whose measured candidates the accessibility audit read as clipped text.
struct FigureColumns<Content: View>: View {
    @ViewBuilder var content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) { content }
        } else {
            FigureRowLayout(spacing: 12) { content }
        }
    }
}

/// `FigureColumns`' row: one equal column per figure when the widest figure
/// fits its column, else two columns, the rows `ColumnsLayout` lays out.
struct FigureRowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        rows(for: proposal.replacingUnspecifiedDimensions().width, subviews: subviews)
            .sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        rows(for: bounds.width, subviews: subviews)
            .placeSubviews(in: bounds, proposal: proposal, subviews: subviews, cache: &cache)
    }

    private func rows(for width: CGFloat, subviews: Subviews) -> ColumnsLayout {
        let count = max(subviews.count, 1)
        let widest = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let column = (width - spacing * CGFloat(count - 1)) / CGFloat(count)
        return ColumnsLayout(columns: widest <= column ? count : min(2, count), spacing: spacing)
    }
}

/// One figure of `FigureColumns`: « 38,6 km » over « À pied », read by
/// VoiceOver as its caption and its value.
struct FigureColumn: View {
    let value: String
    let caption: Text
    /// What VoiceOver says instead of the caption and the value, when they
    /// read badly aloud (« 9:30 /km »).
    var spokenCaption: Text?
    var spokenValue: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .tabularFont(.title2, weight: .bold)
                .foregroundStyle(FouleeColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            caption
                .font(FouleeFont.subheadline)
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenCaption ?? caption)
        .accessibilityValue(spokenValue ?? value)
    }
}
