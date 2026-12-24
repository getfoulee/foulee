import Foundation

/// One time-bucketed value of a `MetricID` — a calendar day (week/month
/// ranges) or an hour (today range). `value` is already in the metric's
/// display unit (steps, minutes, km, kcal).
nonisolated public struct MetricPoint: Equatable, Sendable, Identifiable {
    public var date: Date
    public var value: Double

    public var id: Date { date }

    public init(
        date: Date,
        value: Double
    ) {
        self.date = date
        self.value = value
    }
}

nonisolated public extension [MetricPoint] {
    /// The mean per day over `days`, the days of the period elapsed so far,
    /// the empty ones included: three days at 30 min in a week read on its
    /// seventh day make 13, not 30.
    func average(overDays days: Int) -> Double {
        guard days > 0 else { return 0 }
        return reduce(0) { $0 + $1.value } / Double(days)
    }

    /// One point per calendar month, dated at the month's first day and
    /// carrying the sum of its days, in order: the bars of a year.
    func monthlyTotals(calendar: Calendar = .iso8601Monday) -> [MetricPoint] {
        var totals: [Date: Double] = [:]
        for point in self {
            let month = calendar.dateInterval(of: .month, for: point.date)?.start ?? point.date
            totals[month, default: 0] += point.value
        }
        return totals.keys.sorted().map { MetricPoint(date: $0, value: totals[$0] ?? 0) }
    }

    /// The bucket `date` falls in, among buckets in order: the last one that
    /// starts at or before it, the first one for a date before them all.
    func bucket(containing date: Date) -> MetricPoint? {
        last { $0.date <= date } ?? first
    }
}
