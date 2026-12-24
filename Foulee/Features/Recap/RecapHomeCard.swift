import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The way into the Bilan from the home (issues #344, #346, #350, #363,
/// #1415): « Ta semaine », « 4/7 jours tenus › » and the seven days, Monday
/// first — kept, today, missed, rest or still to come — so the section already
/// tells something before it is tapped. A tap opens the week and its outings;
/// the month is one tap away in the Bilan (#1313).
struct RecapHomeCard: View {
    let goalMinutes: Int
    let activeDays: Set<Weekday>
    /// Today's minutes: today is part of the week, so the card reads again
    /// whenever they move.
    let todayMinutes: Int
    /// Where the Bilan zooms from (#918).
    var zoom: Namespace.ID?
    var onOpen: () -> Void

    /// The name the Bilan zooms from and back to (#918).
    static let zoomID = "recap"

    private let store = RecapStore.home
    @Dependency(\.date) private var date

    var body: some View {
        Button(action: onOpen) { weekPreview }
            .buttonStyle(.pressable)
            .accessibilityIdentifier(TodayAccessibility.weekCard)
            .frame(maxWidth: .infinity, alignment: .leading)
            .zoomSource(id: Self.zoomID, in: zoom)
            .task(id: "\(goalMinutes)-\(activeDays.bitmask)-\(todayMinutes)") {
                await store.load(goalMinutes: goalMinutes, activeDays: activeDays)
            }
    }

    private var strip: WeekStrip? {
        store.recaps[.week].map { WeekStrip(recap: $0, activeDays: activeDays, now: date.now) }
    }

    private var weekPreview: some View {
        let strip = strip
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Ta semaine")
                    .font(FouleeFont.title2)
                    .foregroundStyle(FouleeColor.ink)
                Spacer(minLength: 8)
                if let strip, strip.plannedDays > 0 {
                    Text("\(strip.keptDays)/\(strip.plannedDays) jours tenus")
                        .tabularFont(.callout)
                        .foregroundStyle(FouleeColor.secondaryText)
                }
                Image(systemName: FouleeIcon.chevron)
                    .font(FouleeFont.footnote.weight(.semibold))
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            if let strip {
                WeekStripRow(strip: strip)
            } else {
                Text("Ta semaine, du lundi à aujourd'hui, jour par jour.")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ta semaine")
        .accessibilityValue(weekAccessibilityValue(strip))
        .accessibilityHint("Ouvre le Bilan de la semaine et ses séances")
    }

    /// « 4 jours tenus sur 7, 1 heure et 5 minutes » — written « 4/7 jours
    /// tenus », which VoiceOver would read as a fraction.
    private func weekAccessibilityValue(_ strip: WeekStrip?) -> String {
        guard let recap = store.recaps[.week], let strip else { return "" }
        let minutes = spokenDurationText(minutes: recap.totals.minutes)
        guard strip.plannedDays > 0 else { return minutes }
        return "\(String(localized: "\(strip.keptDays) jours tenus sur \(strip.plannedDays)")), \(minutes)"
    }
}
