import FouleeDesignSystem
import SwiftUI

/// One action under the hero card's main button (#1207): « Sur l'iPhone »
/// or « Sur ma Forerunner », then « Autre sport ».
struct HeroLink: Identifiable {
    let title: String
    let icon: String
    var identifier: String?
    let action: () -> Void

    var id: String { title }
}

/// The hero card's other actions as links under its one main button (#1207):
/// 15 pt semibold, readable purple, 44 pt high at least, a thin rule between
/// two. At the accessibility sizes, one under the other.
struct HeroLinkRow: View {
    let links: [HeroLink]

    var body: some View {
        AdaptiveStack(stacked: VStackLayout(spacing: 0), regular: HStackLayout(spacing: 0)) {
            ForEach(Array(links.enumerated()), id: \.element.id) { index, link in
                if index > 0 {
                    Rectangle()
                        .fill(FouleeColor.secondaryText.opacity(0.3))
                        .frame(width: 1, height: 20)
                        .accessibilityHidden(true)
                }
                Button(action: link.action) {
                    Label(link.title, systemImage: link.icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ReadablePalette.purpleText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        // The whole cell takes the tap, not only the glyphs.
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(link.identifier ?? link.title)
            }
        }
    }
}
