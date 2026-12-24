import Foundation

nonisolated public extension Calendar {
    /// The start of the day `offset` days from the day `date` falls in.
    ///
    /// Where the clocks go forward at midnight (Cairo, Santiago, Beirut,
    /// Havana, the Azores) that day starts at 01:00, and a day added to 01:00
    /// is 01:00 again: a date reached by adding days to a day's start is only
    /// in the right day, it is not that day's start. Every day used as a key
    /// or as a bound goes through here (#1561).
    func startOfDay(_ offset: Int, daysFrom date: Date) -> Date {
        let start = startOfDay(for: date)
        return self.date(byAdding: .day, value: offset, to: start).map { startOfDay(for: $0) } ?? start
    }

    /// The start of each day from the day `start` falls in up to `end`,
    /// excluded, oldest first.
    func days(from start: Date, to end: Date) -> [Date] {
        var days: [Date] = []
        var cursor = startOfDay(for: start)
        while cursor < end {
            days.append(cursor)
            let next = startOfDay(1, daysFrom: cursor)
            guard next > cursor else { break }
            cursor = next
        }
        return days
    }
}
