import Foundation
import Testing
@testable import FouleeDomain

@Suite("Metric points")
struct MetricPointTests {
    private var calendar: Calendar {
        var calendar = Calendar.iso8601Monday
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .gmt
        return calendar
    }

    private func day(_ month: Int, _ day: Int, value: Double) throws -> MetricPoint {
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
        return MetricPoint(date: date, value: value)
    }

    @Test("The average counts the empty days of the period")
    func averageOverElapsedDays() throws {
        let week = try [day(12, 7, value: 30), day(12, 8, value: 0), day(12, 9, value: 30), day(12, 10, value: 30)]
        #expect(week.average(overDays: 7).rounded() == 13)
        #expect(week.average(overDays: 4) == 22.5)
    }

    @Test("No day elapsed, no average")
    func averageOverNoDay() throws {
        #expect([MetricPoint]().average(overDays: 0) == 0)
        #expect(try [day(12, 7, value: 30)].average(overDays: 0) == 0)
    }

    @Test("A year's days add up month by month, in order, across the clock change")
    func monthlyTotals() throws {
        let days = try [
            day(3, 28, value: 5), day(3, 29, value: 7), day(3, 31, value: 1),
            day(1, 1, value: 10), day(1, 31, value: 20),
            day(4, 1, value: 4)
        ]
        let months = days.monthlyTotals(calendar: calendar)
        #expect(months.map(\.value) == [30, 13, 4])
        #expect(months.map(\.date) == (try [day(1, 1, value: 0), day(3, 1, value: 0), day(4, 1, value: 0)].map(\.date)))
    }

    @Test("A date belongs to the bucket that started last before it")
    func bucketContaining() throws {
        let months = try [day(10, 1, value: 1), day(11, 1, value: 2), day(12, 1, value: 3)]
        #expect(months.bucket(containing: try day(11, 28, value: 0).date)?.value == 2)
        #expect(months.bucket(containing: try day(12, 1, value: 0).date)?.value == 3)
        #expect(months.bucket(containing: try day(9, 30, value: 0).date)?.value == 1)
        #expect([MetricPoint]().bucket(containing: .distantPast) == nil)
    }
}
