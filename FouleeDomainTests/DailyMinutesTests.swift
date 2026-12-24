import Foundation
import Testing
@testable import FouleeDomain

/// A history read in one time zone and counted in another: two of its
/// midnights can fall inside a single local day.
@Suite("DailyMinutes by day")
struct DailyMinutesByDayTests {
    /// Fixed at UTC+1, with no daylight saving time.
    private let fixed: Calendar
    /// Paris midnights from 29 March to 2 April 2024. The 31st lasts 23 hours
    /// there, so 31 March and 1 April both fall on 31 March at UTC+1.
    private let history: [DailyMinutes]

    init() throws {
        var fixed = Calendar(identifier: .gregorian)
        fixed.timeZone = try #require(TimeZone(secondsFromGMT: 3_600))
        self.fixed = fixed
        var paris = Calendar(identifier: .gregorian)
        paris.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
        let first = try #require(paris.date(from: DateComponents(year: 2024, month: 3, day: 29)))
        history = try [30, 30, 10, 40, 30].enumerated().map { offset, minutes in
            DailyMinutes(
                date: try #require(paris.date(byAdding: .day, value: offset, to: first)),
                minutes: minutes
            )
        }
    }

    private func day(_ month: Int, _ day: Int) throws -> Date {
        try #require(fixed.date(from: DateComponents(year: 2024, month: month, day: day)))
    }

    @Test("Two entries on the same day keep the larger value")
    func duplicateDayKeepsTheMax() throws {
        let byDay = history.minutesByDay(calendar: fixed)
        #expect(try byDay == [day(3, 29): 30, day(3, 30): 30, day(3, 31): 40, day(4, 1): 30])
    }

    @Test("Distinct days are untouched")
    func distinctDays() throws {
        let days = try [DailyMinutes(date: day(3, 29), minutes: 12), DailyMinutes(date: day(3, 30), minutes: 0)]
        #expect(try days.minutesByDay(calendar: fixed) == [day(3, 29): 12, day(3, 30): 0])
    }

    @Test("The streak counts a history holding the same day twice")
    func streakToleratesDuplicateDay() throws {
        let noon = try day(4, 1).addingTimeInterval(12 * 3_600)
        #expect(StreakCalculator.current(history: history, goalMinutes: 30, today: noon, calendar: fixed) == 4)
        #expect(StreakCalculator.best(history: history, goalMinutes: 30, calendar: fixed) == 4)
    }
}
