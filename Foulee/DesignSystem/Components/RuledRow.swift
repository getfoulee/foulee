import FouleeDesignSystem
import SwiftUI

/// Cells side by side with a thin rule between two (#1207, #1607): the links
/// under « Démarrer », the day's other figures. At the accessibility sizes,
/// one under the other.
struct RuledRow<Item: Identifiable, Cell: View>: View {
    let items: [Item]
    @ViewBuilder var cell: (Item) -> Cell

    var body: some View {
        AdaptiveStack(stacked: VStackLayout(spacing: 0), regular: HStackLayout(spacing: 0)) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Rectangle()
                        .fill(FouleeColor.secondaryText.opacity(0.3))
                        .frame(width: 1, height: 20)
                        .accessibilityHidden(true)
                }
                cell(item)
            }
        }
    }
}
