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
        today: Date,
        readsFrom: Date?,
        calendar: Calendar = .current
    ) -> Bool {
        guard let readsFrom else { return false }
        let first = calendar.startOfDay(for: readsFrom)
        let startOfToday = calendar.startOfDay(for: today)
        let todayMinutes = history.first { calendar.isDate($0.date, inSameDayAs: today) }?.minutes ?? 0
        // The longest streak the readable days could hold: every day met,
        // today as it stands.
        let everyDayMet = sequence(first: first) { calendar.date(byAdding: .day, value: 1, to: $0) }
            .prefix { $0 <= startOfToday }
            .map { DailyMinutes(date: $0, minutes: $0 == startOfToday ? todayMinutes : goalMinutes) }
        let weekdays = activeDays.calendarWeekdays
        let longest = current(history: everyDayMet, goalMinutes: goalMinutes, activeWeekdays: weekdays, today: today, calendar: calendar)
        let streak = current(history: history, goalMinutes: goalMinutes, activeWeekdays: weekdays, today: today, calendar: calendar)
        return longest > 0 && streak >= longest
    }
}
