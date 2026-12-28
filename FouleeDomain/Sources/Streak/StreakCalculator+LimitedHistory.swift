import Foundation

/// iOS 27 lets the user open only part of their Santé history to an app
/// (#1055). The days before it read as empty: a streak that reaches back to
/// the first readable day may be longer, and the record may be beyond it.
nonisolated public extension StreakCalculator {
    /// Whether the current streak runs back to `readsFrom`, the first day
    /// Santé shares: it is then « au moins » that long. `false` with the whole
    /// history (`readsFrom` is `nil`) or when a missed day ends it sooner.
    static func reachesHistoryStart(
        history: [DailyMinutes],
        goalMinutes: Int,
        activeDays: Set<Weekday>,
        paused: Set<Date> = [],
        today: Date,
        readsFrom: Date?,
        calendar: Calendar = .current
    ) -> Bool {
        guard let readsFrom else { return false }
        let read = history.minutesByDay(calendar: calendar)
        let asRead = paused.union([calendar.startOfDay(for: today)])
        // The longest streak the readable days could hold: every day met,
        // today and the paused days as they stand.
        let everyDayMet = calendar.days(from: readsFrom, to: calendar.startOfDay(1, daysFrom: today))
            .map { DailyMinutes(date: $0, minutes: asRead.contains($0) ? read[$0] ?? 0 : goalMinutes) }
        let weekdays = activeDays.calendarWeekdays
        func streak(_ days: [DailyMinutes]) -> Int {
            current(history: days, goalMinutes: goalMinutes, activeWeekdays: weekdays, paused: paused, today: today, calendar: calendar)
        }
        let longest = streak(everyDayMet)
        return longest > 0 && streak(history) >= longest
    }
}
