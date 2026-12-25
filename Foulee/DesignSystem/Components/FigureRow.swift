import FouleeDesignSystem
import SwiftUI

/// Figures side by side, split by thin rules — or one under the other at the
/// accessibility sizes (#408, #597), where a third of the width cut « Moyenne »
/// mid-word.
struct FigureRow<Content: View>: View {
    var spacing: CGFloat = 0
    var ruleHeight: CGFloat = 34
    @ViewBuilder var content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 14) { content }
        } else {
            HStack(spacing: spacing) {
                Group(subviews: content) { figures in
                    ForEach(figures) { figure in
                        if figure.id != figures.first?.id { rule }
                        figure
                    }
                }
            }
        }
    }

    private var rule: some View {
        Rectangle()
            .fill(FouleeColor.hairline)
            .frame(width: 1, height: ruleHeight)
    }
}

/// One figure of a `FigureRow`, centred over its caption: « 12 » over
/// « objectifs tenus », « 8 240 pas » over « Total ». VoiceOver reads the
/// caption, then the figure.
struct FigureRowCell: View {
    let value: String
    let label: LocalizedStringResource

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .scaledNumericFont(size: 20, weight: .semibold)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(label)
                .font(FouleeFont.caption)
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}
