import FouleeDesignSystem
import SwiftUI

/// Figures in a row, each over its caption and aligned on the leading edge
/// (#1416, #1420): the Bilan's totals, a session's figures under its banner.
/// One under the other at the accessibility sizes, where a third of the width
/// cut the figures past reading.
struct FigureColumns<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        AdaptiveStack(
            stacked: VStackLayout(alignment: .leading, spacing: 12),
            regular: HStackLayout(alignment: .top, spacing: 12)
        ) {
            content
        }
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
