import FouleeDomain
import Foundation
import Testing

/// Days counted across a change of time in Paris (#1012).
@Suite("Recent days")
struct RecentDaysTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    private func date(_ day: Int, _ month: Int, _ hour: Int, _ minute: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute)))
    }

    @Test("The day the clocks go forward ends at midnight, with no « tomorrow »")
    func spring() throws {
        let window = try #require(calendar.recentDays(1, endingOn: try date(29, 3, 12)))
        #expect(window.lowerBound == (try date(29, 3, 0)))
        #expect(window.upperBound == (try date(30, 3, 0)))
        #expect(window.upperBound.timeIntervalSince(window.lowerBound) == 23 * 3_600)
    }

    @Test("The day the clocks go back keeps its last hour: 23:30 is in it")
    func autumn() throws {
        let window = try #require(calendar.recentDays(1, endingOn: try date(25, 10, 12)))
        #expect(window.contains(try date(25, 10, 23, 30)))
        #expect(window.upperBound == (try date(26, 10, 0)))
        #expect(window.upperBound.timeIntervalSince(window.lowerBound) == 25 * 3_600)
    }

    @Test("A week back starts at midnight seven calendar days ago")
    func week() throws {
        let window = try #require(calendar.recentDays(7, endingOn: try date(30, 3, 8)))
        #expect(window.lowerBound == (try date(24, 3, 0)))
        #expect(window.upperBound == (try date(31, 3, 0)))
    }
}
