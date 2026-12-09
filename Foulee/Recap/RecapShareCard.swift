import FouleeDesignSystem
import FouleeDomain
import Foundation

/// What a shared Bilan says (issue #410): the period's headline figures,
/// worded once so the image and the message sent with it never disagree.
///
/// Pure, built from a `Recap` — the same numbers the Bilan shows, nothing
/// recomputed. What it leaves out is deliberate: no route, no time of day,
/// no heart rate, no water. A picture sent to friends says how the period
/// went, not where or when the wearer goes out.
struct RecapShareCard: Equatable, Sendable {
    struct Stat: Equatable, Sendable, Identifiable {
        var label: String
        var value: String
        var icon: String

        var id: String { label }
    }

    /// « Ma semaine », « Mon mois ».
    var heading: String
    /// The Bilan's own title for the period: « Du 5 oct. au 11 oct. »,
    /// « Septembre 2026 ».
    var periodTitle: String
    /// « 8 h 30 ».
    var minutes: String
    /// « Objectif tenu 6 jours sur 7 », or `nil` when no day was planned.
    var goalLine: String?
    /// Distance and climb when the period has them (#539, #906), the strength
    /// sets, the steps and the sessions, in that order: four at most.
    var stats: [Stat]
    /// « Lundi 5 oct. · 2 h 06 », or `nil` for a period without minutes.
    var bestDay: String?
    /// « Ma semaine sur Foulée : 8 h 30 d'activité. », the sentence the
    /// message opens with.
    var summary: String

    /// The text sent along with the image: the summary, then the site's
    /// Bilan page (issue #629), which opens Foulée where it is installed and
    /// offers the App Store where it is not.
    var message: String {
        "\(summary)\n\(AppLinks.bilan.absoluteString)"
    }

    /// `sets` are the strength sets the watch sent over the period (#906).
    init(recap: Recap, sets: Int = 0) {
        let isWeek = recap.period.kind == .week
        heading = isWeek ? String(localized: "Ma semaine") : String(localized: "Mon mois")
        periodTitle = recap.period.title
        minutes = durationText(minutes: recap.totals.minutes)
        goalLine = Self.goalText(met: recap.goalDaysMet, planned: recap.goalDaysPlanned)
        stats = Self.stats(of: recap.totals, sets: sets)
        bestDay = recap.bestDay.map {
            "\($0.date.shortDayText.capitalized(with: .app)) · \(durationText(minutes: $0.minutes))"
        }
        let (met, planned) = (recap.goalDaysMet, recap.goalDaysPlanned)
        if planned > 0 {
            summary = String(localized: "\(heading) sur Foulée : \(minutes) d'activité, objectif tenu \(met) jours sur \(planned).")
        } else {
            summary = String(localized: "\(heading) sur Foulée : \(minutes) d'activité.")
        }
    }

    /// No « 0,0 km » on a week at the gym (#906): the distance only when the
    /// period has one, its sets when the watch counted some. The steps make
    /// way past four figures: the card has room for four.
    static func stats(of totals: Recap.Totals, sets: Int) -> [Stat] {
        var stats: [Stat] = []
        if totals.distanceKm >= 0.05 {
            stats.append(Stat(
                label: String(localized: "Distance"),
                value: totals.distanceKm.kmText(fractionDigits: 1),
                icon: FouleeIcon.distance
            ))
        }
        if totals.climbMeters >= 1 {
            stats.append(Stat(
                label: String(localized: "Dénivelé"),
                value: "\(Int(totals.climbMeters.rounded()).groupedText()) m",
                icon: FouleeIcon.climb
            ))
        }
        if sets > 0 {
            stats.append(Stat(label: String(localized: "Séries"), value: "\(sets)", icon: ActivityGlyph.strength))
        }
        if stats.count < 3 {
            stats.append(Stat(label: String(localized: "Pas"), value: totals.steps.groupedText(), icon: FouleeIcon.footsteps))
        }
        stats.append(Stat(
            label: totals.outings > 1 ? String(localized: "Séances") : String(localized: "Séance"),
            value: "\(totals.outings)",
            icon: FouleeIcon.sessions
        ))
        return stats
    }

    /// « Objectif tenu 6 jours sur 7 » — « jour » stays singular below two,
    /// as French has it; English counts the planned days instead.
    static func goalText(met: Int, planned: Int) -> String? {
        guard planned > 0 else { return nil }
        return String(localized: "Objectif tenu \(met) jours sur \(planned)")
    }
}

nonisolated extension Recap {
    /// The days cut into Monday-first weeks of seven, `nil` before the first
    /// day and after the last — a month laid out as a calendar (issue #410).
    var calendarWeeks: [[Day?]] {
        let leading = days.first.map { (Calendar.iso8601Monday.component(.weekday, from: $0.date) + 5) % 7 } ?? 0
        var cells: [Day?] = Array(repeating: nil, count: leading) + days.map(Optional.some)
        cells += Array(repeating: nil, count: (7 - cells.count % 7) % 7)
        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
    }
}
