import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The day's distance and calories on one line (#1607), each opening its
/// statistics. The minutes and the steps are on the goal card, which opens
/// theirs; the week is « Ta semaine ».
///
/// It replaces a glass card of four tiles, each with its week under it, that
/// repeated the goal card and the week's card and read Santé on its own.
struct TodayDayFigures: View {
    var snapshot: TodaySnapshot
    /// Where each figure's statistics screen zooms from (#918).
    var zoom: Namespace.ID?
    var onSelectMetric: (MetricID) -> Void

    private struct Figure: Identifiable {
        let metric: MetricID
        let value: String
        var id: MetricID { metric }
    }

    private var figures: [Figure] {
        [
            Figure(metric: .distance, value: snapshot.distanceKm.kmText(fractionDigits: 1)),
            Figure(metric: .calories, value: "\(snapshot.calories.groupedText()) kcal")
        ]
    }

    var body: some View {
        RuledRow(items: figures) { figure in
            Button { onSelectMetric(figure.metric) } label: {
                HStack(spacing: 8) {
                    Image(systemName: figure.metric.glyph)
                        .foregroundStyle(figure.metric.labelTint)
                    Text(verbatim: figure.value)
                        .tabularFont(.headline, weight: .semibold)
                        .foregroundStyle(FouleeColor.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .font(FouleeFont.headline)
                .frame(maxWidth: .infinity, minHeight: 44)
                // The whole cell takes the tap, not only the glyphs.
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .zoomSource(id: figure.metric, in: zoom)
            .accessibilityLabel(Text(figure.metric.title))
            .accessibilityValue(Text(verbatim: figure.value))
            .accessibilityHint("Voir les statistiques")
            .accessibilityIdentifier(TodayAccessibility.metricCard(figure.metric))
        }
    }
}
