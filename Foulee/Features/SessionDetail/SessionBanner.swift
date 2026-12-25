import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The head of one session, at its end and in its detail (#1420): the
/// Bilan's streak banner turned to a session. The sport over its
/// illustration, so the session is known at a glance; its duration large,
/// the figure first; and when. An outing that changed sport shows the sport
/// done longest; a sport without an illustration, its tint and glyph
/// (`SportPanorama`), so the banner reads the same without one.
struct SessionBanner<Badge: View>: View {
    let summary: WorkoutSummary
    /// « Course terminée » at the end, « Course » in the detail.
    let title: String
    /// What stands in the illustration's sky: the end's check.
    @ViewBuilder var badge: Badge

    var body: some View {
        SportPanorama(summary.panoramaSport) {
            VStack(alignment: .leading, spacing: 2) {
                // The words wrap at the larger text sizes rather than being
                // cut (#1444); the banner grows with them.
                Label(title, systemImage: summary.panoramaSport?.descriptor.glyph ?? ActivityGlyph.mixedCardio)
                    .font(FouleeFont.headline)
                    .foregroundStyle(FouleeColor.highlight)
                    .fixedSize(horizontal: false, vertical: true)
                    // Clear of the badge, which stands in the same corner.
                    .padding(.trailing, Badge.self == EmptyView.self ? 0 : 48)
                // The session clock's own format: hours once past the hour,
                // « 1:06:31 », never « 66:31 ».
                Text(summary.durationSeconds.walkClockText)
                    .scaledNumericFont(size: 52)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("\(Self.dayText(of: summary.startedAt)) · \(summary.timeRangeText)")
                    .font(FouleeFont.subheadline.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // One element: the clock alone, « 24:10 », is read as a time of day.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isHeader)
        }
        .overlay(alignment: .topTrailing) { badge }
    }

    private var spoken: String {
        [
            title,
            Self.dayText(of: summary.startedAt),
            spokenDurationText(seconds: summary.durationSeconds),
            summary.timeRangeSpokenText
        ]
        .joined(separator: ", ")
    }

    /// « Aujourd'hui », « Hier », then the date.
    private static func dayText(of date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return String(localized: "Aujourd'hui") }
        if calendar.isDateInYesterday(date) { return String(localized: "Hier") }
        return date.sentenceDayText
    }
}

extension SessionBanner where Badge == EmptyView {
    init(summary: WorkoutSummary, title: String) {
        self.init(summary: summary, title: title) { EmptyView() }
    }
}

extension FigureColumn {
    /// A session's figure, as the sport says it (ADR 0027).
    init(_ figure: SessionFigure) {
        self.init(
            value: figure.value,
            caption: Text(figure.title),
            spokenCaption: Text(figure.spokenTitle),
            spokenValue: figure.spokenValue
        )
    }
}
