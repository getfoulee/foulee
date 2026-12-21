import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The day picked in the Bilan when it holds no outing (issues #348, #443,
/// #1215): how it went against the goal, and what is left to do today. Its
/// outings, when it has some, are in « Sorties de la semaine ».
struct RecapEmptyDay: View {
    let outings: OutingDay
    let ring: Recap.Day
    let goalMinutes: Int

    @Dependency(\.date) private var date

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            HStack(spacing: 12) {
                Image(systemName: emptyIcon)
                    .scaledSystemFont(size: 18)
                    .foregroundStyle(FouleeColor.secondaryText)
                VStack(alignment: .leading, spacing: 2) {
                    Text(emptyTitle)
                        .font(FouleeFont.footnote)
                        .foregroundStyle(FouleeColor.secondaryText)
                    if let emptyHint {
                        Text(emptyHint)
                            .font(FouleeFont.footnote.weight(.semibold))
                            .foregroundStyle(FouleeColor.accentMid)
                    }
                }
                Spacer()
            }
            .padding(14)
            .fouleeGlass(cornerRadius: FouleeRadius.inner)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(FouleeFont.title3)
            HStack(spacing: 8) {
                if ring.minutes > 0 {
                    Text("\(durationText(minutes: ring.minutes)) d'activité")
                        .font(FouleeFont.footnote)
                        .foregroundStyle(FouleeColor.secondaryText)
                }
                if ring.minutes >= goalMinutes, ring.minutes > 0 {
                    Label("Objectif atteint", systemImage: FouleeIcon.check)
                        .font(FouleeFont.footnote.weight(.semibold))
                        .foregroundStyle(FouleeColor.success)
                }
            }
        }
    }

    // MARK: - A day without an outing (issue #443)

    private var isToday: Bool {
        Calendar.current.isDate(outings.day, inSameDayAs: date.now)
    }

    private var emptyIcon: String {
        guard ring.isPlanned else { return FouleeIcon.morning }
        return isToday ? FouleeIcon.mixedCardio : FouleeIcon.night
    }

    /// Today is still open: it is « pas encore », not « aucune ».
    private var emptyTitle: LocalizedStringResource {
        guard ring.isPlanned else { return "Jour de repos : rien de prévu" }
        return isToday ? "Pas encore de séance aujourd'hui" : "Aucune séance enregistrée"
    }

    /// What is left to do today, the question the Bilan is opened with at
    /// midday. Nothing on a past day: it can no longer change.
    private var emptyHint: LocalizedStringResource? {
        guard isToday, ring.isPlanned, ring.minutes < goalMinutes else { return nil }
        return "Encore \(durationText(minutes: goalMinutes - ring.minutes)) pour ton objectif"
    }

    private var title: String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date.now)
        if calendar.isDate(outings.day, inSameDayAs: today) { return String(localized: "Aujourd'hui") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
           calendar.isDate(outings.day, inSameDayAs: yesterday) { return String(localized: "Hier") }
        return outings.day.dayText.capitalized(with: .app)
    }
}
