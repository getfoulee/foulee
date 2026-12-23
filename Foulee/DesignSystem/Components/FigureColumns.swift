import FouleeDesignSystem
import SwiftUI

/// Figures in a row, each over its caption and aligned on the leading edge
/// (#1416, #1420): the Bilan's totals, a session's figures under its banner.
/// One under the other at the accessibility sizes, where a third of the width
/// cut the figures past reading.
///
/// The row shares one size (#1459): the largest of `valueStyles` at which
/// every figure fits, rather than each figure shrinking on its own, which
/// made one look bigger than its neighbours for no reason. When even the
/// smallest is too wide, the figures go two to a row.
struct FigureColumns<Content: View>: View {
    @ViewBuilder var content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The value's sizes, largest first.
    private static var valueStyles: [Font.TextStyle] { [.title2, .title3, .headline] }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) { content }
        } else {
            ViewThatFits(in: .horizontal) {
                ForEach(Self.valueStyles, id: \.self) { style in
                    HStack(alignment: .top, spacing: 12) { content }
                        .environment(\.figureValueStyle, style)
                }
                ColumnsLayout(columns: 2, spacing: 12) { content }
                    .environment(\.figureValueStyle, .title3)
            }
        }
    }
}

extension EnvironmentValues {
    /// The size `FigureColumns` gives its row's values.
    @Entry var figureValueStyle: Font.TextStyle = .title2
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

    @Environment(\.figureValueStyle) private var valueStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .tabularFont(valueStyle, weight: .bold)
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
