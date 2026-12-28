import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import WidgetKit

/// Foulée's streak complication — shows up on the watch face in three
/// families:
/// - circular: small pill with a flame and the streak number
/// - rectangular: flame icon + number + caption
/// - inline: text-only line "🔥 12 j"
struct StreakComplication: Widget {

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WatchComplicationKind.streak, provider: StreakProvider()) { entry in
            StreakComplicationView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Jours d'affilée")
        // Same compile-time constraint as the iPhone widget's gallery text
        // (issue #222): it cannot follow the activity preference, so it has to
        // hold for a walker and a runner alike. Kept word-for-word identical to
        // `StreakWidget`'s so the two galleries read as one app.
        .description("Le nombre de jours d'affilée où tu as bougé.")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

struct StreakComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StreakEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circularView
            case .accessoryRectangular: rectangularView
            case .accessoryInline: inlineView
            default: inlineView
            }
        }
        // « 12 j » is read « 12 j » (issue #600).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.spokenText)
    }

    private var flame: String { FouleeIcon.streak(entry) }

    /// Fixed sizes: three lines fill the disc, which has no room to grow.
    private var circularView: some View {
        VStack(spacing: 0) {
            Image(systemName: flame)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(FouleeColor.flame)
            Text(verbatim: entry.figure)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text("j")
                .font(FouleeFont.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    /// The rectangle has room: its sizes follow the text size, on one line.
    private var rectangularView: some View {
        HStack(spacing: 8) {
            Image(systemName: flame)
                .scaledSystemFont(size: 22, weight: .bold)
                .foregroundStyle(FouleeColor.flame)
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.daysText)
                    .scaledNumericFont(size: 18)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(caption)
                    .font(FouleeFont.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var caption: LocalizedStringResource {
        if entry.isPaused { return "En pause" }
        return entry.isAtRisk ? "À sauver ce soir" : "d'affilée · Foulée"
    }

    private var inlineView: some View {
        Label(entry.inARowText, systemImage: flame)
    }
}
