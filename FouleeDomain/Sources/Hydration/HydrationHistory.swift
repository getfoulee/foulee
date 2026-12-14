import Foundation

/// The week's water so far (issues #355, #363), read like the Bilan reads
/// minutes: Monday through today, one day each, zero-filled, how many of them
/// held the goal — and the days still to come, drawn but never counted.
nonisolated public struct HydrationHistory: Equatable, Sendable {
    public struct Day: Identifiable, Equatable, Sendable {
        public var date: Date
        public var milliliters: Int

        public var id: Date { date }

        public init(date: Date, milliliters: Int) {
            self.date = date
            self.milliliters = milliliters
        }
    }

    /// Days of history read: enough for any week so far, today included.
    public static let window = 7

    /// Monday first, today last.
    public var days: [Day]
    /// The rest of the week, through Sunday.
    public var daysToCome: [Date] = []
    public var goalML: Int

    public init(days: [Day], daysToCome: [Date] = [], goalML: Int) {
        self.days = days
        self.daysToCome = daysToCome
        self.goalML = goalML
    }

    /// Days whose total reached the goal.
    public var goalDaysMet: Int {
        days.filter { HydrationMath.reachedGoal(intakeML: $0.milliliters, goalML: goalML) }.count
    }

    /// Mean of the days, today included, in millilitres.
    public var averageML: Int {
        guard !days.isEmpty else { return 0 }
        return days.map(\.milliliters).reduce(0, +) / days.count
    }

    /// The week of `now` so far, filled from the daily series: a day the
    /// series does not hold, or holds as zero, is a day without water.
    public static func make(series: [MetricPoint], goalML: Int, now: Date, calendar: Calendar = .iso8601Monday) -> HydrationHistory {
        let week = RecapPeriod.weekSoFar(at: now, calendar: calendar)
        let byDay = Dictionary(series.map { (calendar.startOfDay(for: $0.date), $0.value) }, uniquingKeysWith: +)
        return HydrationHistory(
            days: week.days(calendar: calendar).map { Day(date: $0, milliliters: Int((byDay[$0] ?? 0).rounded())) },
            daysToCome: week.daysToCome(calendar: calendar),
            goalML: goalML
        )
    }
}
