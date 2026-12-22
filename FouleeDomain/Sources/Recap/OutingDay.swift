import Foundation

/// One day of a recap and the outings filed under it — what the Bilan shows
/// when a day is picked (issues #218, #317, #348, #350).
nonisolated public struct OutingDay: Identifiable, Equatable, Sendable {
    public let day: Date
    public let workouts: [WorkoutSummary]

    public var id: Date { day }

    public init(day: Date, workouts: [WorkoutSummary]) {
        self.day = day
        self.workouts = workouts
    }

    /// Every day of `period`, in order, each holding the deduplicated outings
    /// that began on it, newest first (issue #361).
    ///
    /// Taking its calendar as a parameter, so a test can reach it (#218). The
    /// order below is what the tests on `WorkoutDeduplication` and
    /// `OutingGrouping` cannot see on their own:
    ///
    /// - **Legs are rejoined first** (#317): an outing must meet a copy of
    ///   itself from another writer as one session, or the copy would swallow
    ///   its first leg and leave the others as rows of their own.
    /// - **Then deduplicated, then grouped by day** (#218): the copies of one
    ///   outing come from different writers and can start seconds apart, so a
    ///   session begun just before midnight can have its twin recorded just
    ///   after. Grouping first would file them under two days, where neither
    ///   bucket would ever see the overlap.
    public static func days(in period: RecapPeriod, from workouts: [WorkoutSummary], calendar: Calendar = .iso8601Monday) -> [OutingDay] {
        let outings = WorkoutDeduplication.collapsingOverlaps(OutingGrouping.groupingLegs(workouts))
        let byDay = Dictionary(grouping: outings) { calendar.startOfDay(for: $0.startedAt) }
        return period.days(calendar: calendar).map { day in
            OutingDay(day: day, workouts: (byDay[day] ?? []).sorted { $0.startedAt > $1.startedAt })
        }
    }

    /// The outing of `days` that covers any of `interval`: the one a session
    /// notification announced (issue #530), whichever writer's copy the
    /// Bilan kept.
    public static func outing(overlapping interval: DateInterval, in days: [OutingDay]) -> WorkoutSummary? {
        days.lazy.flatMap(\.workouts).first { $0.startedAt < interval.end && interval.start < $0.endedAt }
    }

    /// What to do with an outing asked for by its clock (#1312): open it once
    /// `days` hold it; wait while they are not read, or are only what was kept
    /// from before (`isRead` false), which cannot know an outing that just
    /// ended; give up once a read has come back without it.
    public static func step(toward interval: DateInterval, in days: [OutingDay]?, isRead: Bool) -> PendingOutingStep {
        if let days, let outing = outing(overlapping: interval, in: days) { return .open(outing) }
        return isRead ? .drop : .wait
    }

    /// The day the Bilan opens on (issue #443): today when the period holds
    /// it, outing or not, and otherwise the period's last day.
    ///
    /// Not the last day with an outing, as it used to be. Before the day's
    /// walk that was yesterday, at the very moment the wearer opens the app to
    /// see what is left to do today.
    public static func initialSelection(
        among days: [Date],
        today: Date,
        calendar: Calendar = .iso8601Monday
    ) -> Date? {
        days.first { calendar.isDate($0, inSameDayAs: today) } ?? days.last
    }
}

/// The answer of `OutingDay.step(toward:in:isRead:)`.
nonisolated public enum PendingOutingStep: Equatable, Sendable {
    case open(WorkoutSummary)
    case wait
    case drop
}

/// « Sorties de la semaine » in the Bilan (#1215): every outing of the period,
/// grouped by day, the newest day on top, with their count and total.
nonisolated public struct PeriodOutings: Equatable, Sendable {
    /// The days that hold an outing, newest first, each keeping its outings
    /// newest first.
    public let days: [OutingDay]

    public init(days: [OutingDay]) {
        self.days = days.filter { !$0.workouts.isEmpty }.sorted { $0.day > $1.day }
    }

    public var count: Int { days.reduce(0) { $0 + $1.workouts.count } }

    /// The sport whose illustration heads the Bilan (#1416): the newest
    /// outing's, so the banner only changes with what was done. `nil` for a
    /// period without one, or whose newest outing is a sport Foulée cannot
    /// name: the banner is then neutral.
    public var panoramaSport: SportID? {
        days.first?.workouts.first?.panoramaSport
    }

    public var totalSeconds: TimeInterval {
        days.reduce(0) { $0 + $1.workouts.reduce(0) { $0 + $1.durationSeconds } }
    }

    /// The first `limit` outings, still grouped by day: a month shows its
    /// five newest before « Voir les N sorties ».
    public func prefix(_ limit: Int) -> [OutingDay] {
        var left = limit
        var kept: [OutingDay] = []
        for day in days where left > 0 {
            let workouts = Array(day.workouts.prefix(left))
            left -= workouts.count
            kept.append(OutingDay(day: day.day, workouts: workouts))
        }
        return kept
    }
}
