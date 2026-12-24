import Foundation
import Testing
@testable import FouleeDomain

/// « Semaine », « Mois » and « Année » mean the calendar period so far (#1026).
@Suite("Calendar period")
struct CalendarPeriodTests {
    private var calendar: Calendar {
        var calendar = Calendar.iso8601Monday
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .gmt
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 15) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    @Test("A Thursday is the fourth day of its week")
    func week() throws {
        let thursday = try date(2026, 12, 10)
        #expect(CalendarPeriod.week.daysSoFar(at: thursday, calendar: calendar) == 4)
        #expect(CalendarPeriod.week.start(containing: thursday, calendar: calendar) == (try date(2026, 12, 7, hour: 0)))
    }

    @Test("The 13th is the thirteenth day of its month, the 1st the first")
    func month() throws {
        #expect(CalendarPeriod.month.daysSoFar(at: try date(2026, 12, 13), calendar: calendar) == 13)
        #expect(CalendarPeriod.month.daysSoFar(at: try date(2026, 12, 1), calendar: calendar) == 1)
    }

    @Test("The year counts from 1 January, across the clock change")
    func year() throws {
        #expect(CalendarPeriod.year.daysSoFar(at: try date(2026, 1, 1), calendar: calendar) == 1)
        #expect(CalendarPeriod.year.daysSoFar(at: try date(2026, 12, 31), calendar: calendar) == 365)
    }

    @Test("A year spans 1 January to the last second of 31 December")
    func yearSpan() throws {
        let span = CalendarPeriod.year.span(containing: try date(2026, 3, 9), calendar: calendar)
        #expect(span.lowerBound == (try date(2026, 1, 1, hour: 0)))
        #expect(span.upperBound == (try date(2027, 1, 1, hour: 0)).addingTimeInterval(-1))
    }
}
