import Foundation

nonisolated public extension Calendar {
    /// The last `daysBack` days, today included, from midnight to midnight.
    ///
    /// Counted in the calendar's days, never in 24-hour blocks (#1012): the
    /// day the clocks go forward lasts 23 hours and the day they go back 25,
    /// so `startOfToday + 24 h` added an empty « tomorrow » to the charts in
    /// spring and lost the last hour of the day in autumn.
    func recentDays(_ daysBack: Int, endingOn now: Date) -> Range<Date>? {
        let start = startOfDay(-(daysBack - 1), daysFrom: now)
        let end = startOfDay(1, daysFrom: now)
        guard start <= end else { return nil }
        return start..<end
    }
}
