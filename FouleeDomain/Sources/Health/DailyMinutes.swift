import Foundation

/// Active minutes accumulated on a single calendar day. Used by the Stats
/// screen and `StreakCalculator`.
nonisolated public struct DailyMinutes: Equatable, Sendable, Identifiable {
    /// Start of the day (local calendar).
    public var date: Date
    public var minutes: Int

    public var id: Date { date }

    public init(
        date: Date,
        minutes: Int
    ) {
        self.date = date
        self.minutes = minutes
    }
}

nonisolated extension Sequence<DailyMinutes> {
    /// Minutes keyed by the start of each entry's day in `calendar`.
    ///
    /// Two entries can land on the same day: a history kept in memory holds
    /// midnights of the time zone it was read in, and after the iPhone changes
    /// zone two of them can fall inside one local day. The larger value wins,
    /// as everywhere minutes of one day meet (`ActiveMinutes.merged`): a sum
    /// would invent minutes, and a dictionary of unique keys would trap.
    public func minutesByDay(calendar: Calendar) -> [Date: Int] {
        Dictionary(map { (calendar.startOfDay(for: $0.date), $0.minutes) }, uniquingKeysWith: Swift.max)
    }
}
