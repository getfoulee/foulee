import Foundation

/// A calendar period so far, as every screen means it (#1026): « Semaine »
/// from Monday, « Mois » from the 1st, « Année » from 1 January, today
/// included. The home, the Bilan and the stats then total the same days.
nonisolated public enum CalendarPeriod: Sendable {
    case week
    case month
    case year

    /// The first day of the period containing `today`.
    public func start(containing today: Date, calendar: Calendar = .iso8601Monday) -> Date {
        let day = calendar.startOfDay(for: today)
        switch self {
        case .week:
            return ISOWeek.days(containing: day, calendar: calendar).first ?? day
        case .month:
            return calendar.dateInterval(of: .month, for: day)?.start ?? day
        case .year:
            return calendar.dateInterval(of: .year, for: day)?.start ?? day
        }
    }

    /// Days from the period's first day to `today`, both included: 1 on a
    /// Monday, the 1st or 1 January.
    public func daysSoFar(at today: Date, calendar: Calendar = .iso8601Monday) -> Int {
        let start = start(containing: today, calendar: calendar)
        let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: today)).day ?? 0
        return days + 1
    }

    /// The whole period containing `today`, from its first instant to its
    /// last second: the extent of a chart that leaves room for the days to
    /// come.
    public func span(containing today: Date, calendar: Calendar = .iso8601Monday) -> ClosedRange<Date> {
        let start = start(containing: today, calendar: calendar)
        let component: Calendar.Component = switch self {
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
        let next = calendar.date(byAdding: component, value: 1, to: start) ?? start
        return start...max(start, next.addingTimeInterval(-1))
    }
}
