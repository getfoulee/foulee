import Foundation
import Testing
@testable import FouleeDomain

/// The head of the redesigned Bilan (#1416): the period's name between its
/// chevrons, and the sport whose illustration stands behind the streak.
@Suite("Bilan — bannière et période")
struct RecapBannerTests {
    private let french = Locale(identifier: "fr_FR")
    private let english = Locale(identifier: "en_US")

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .gmt
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    private func week(from start: Date) throws -> RecapPeriod {
        RecapPeriod(kind: .week, start: start, end: try #require(calendar.date(byAdding: .day, value: 7, to: start)))
    }

    @Test("A week within one month names the month once")
    func weekInOneMonth() throws {
        let period = try week(from: date(2026, 12, 14))
        #expect(period.heading(calendar: calendar, locale: french) == "14 – 20 décembre")
        #expect(period.heading(calendar: calendar, locale: english) == "December 14 – 20")
    }

    @Test("A week across two months names both")
    func weekAcrossMonths() throws {
        let period = try week(from: date(2026, 12, 28))
        #expect(period.heading(calendar: calendar, locale: french) == "28 déc. – 3 janv.")
        #expect(period.heading(calendar: calendar, locale: english) == "Dec 28 – Jan 3")
    }

    @Test("A week in progress is named whole")
    func weekInProgress() throws {
        let start = try date(2026, 12, 14)
        let period = RecapPeriod(kind: .week, start: start, end: try date(2026, 12, 17))
        #expect(period.heading(calendar: calendar, locale: french) == "14 – 20 décembre")
    }

    @Test("A month by its name and year")
    func month() throws {
        let start = try date(2026, 12, 1)
        let period = RecapPeriod(kind: .month, start: start, end: try date(2027, 1, 1))
        #expect(period.heading(calendar: calendar, locale: french) == "Décembre 2026")
    }

    private func workout(_ activity: RecordedActivity, at start: Date) -> WorkoutSummary {
        WorkoutSummary(
            id: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(1_800),
            durationSeconds: 1_800,
            distanceKm: 0,
            activeCalories: 0,
            sourceName: "Foulée",
            activity: activity
        )
    }

    @Test("The banner shows the newest outing's sport")
    func newestSport() throws {
        let monday = try date(2026, 12, 14)
        let friday = try date(2026, 12, 18)
        let outings = PeriodOutings(days: [
            OutingDay(day: monday, workouts: [workout(.running, at: try date(2026, 12, 14, hour: 9))]),
            OutingDay(day: friday, workouts: [
                workout(.cycling, at: try date(2026, 12, 18, hour: 18)),
                workout(.walking, at: try date(2026, 12, 18, hour: 8))
            ])
        ])
        #expect(outings.panoramaSport == .cycling)
    }

    @Test("An empty period, or an unnamed sport, leaves the banner neutral")
    func neutral() throws {
        let day = try date(2026, 12, 14)
        #expect(PeriodOutings(days: [OutingDay(day: day, workouts: [])]).panoramaSport == nil)
        let other = PeriodOutings(days: [OutingDay(day: day, workouts: [workout(.other, at: day)])])
        #expect(other.panoramaSport == nil)
    }
}
