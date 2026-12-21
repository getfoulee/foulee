import Foundation
import Testing
@testable import FouleeDomain

/// The home's week (#1415): seven days, their states and « 4/7 jours tenus ».
@Suite("Week strip")
struct WeekStripTests {
    private let calendar = Calendar.iso8601Monday

    private func day(_ dayOfMonth: Int, hour: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: dayOfMonth, hour: hour)))
    }

    /// The week so far at `now`, the minutes of each day lived in `minutes`,
    /// Monday first.
    private func recap(now: Date, minutes: [Int], activeDays: Set<Weekday>, goal: Int = 30) -> Recap {
        let period = RecapPeriod.weekSoFar(at: now, calendar: calendar)
        let weekdays = activeDays.calendarWeekdays
        let days = zip(period.days(calendar: calendar), minutes).map { date, minutes in
            Recap.Day(date: date, minutes: minutes, isPlanned: weekdays.contains(calendar.component(.weekday, from: date)))
        }
        return Recap(period: period, totals: .init(), previous: .init(), days: days, goalMinutes: goal, goalDaysMet: 0, goalDaysPlanned: 0)
    }

    private func makeStrip(now: Date, minutes: [Int], activeDays: Set<Weekday>) -> WeekStrip {
        WeekStrip(recap: recap(now: now, minutes: minutes, activeDays: activeDays), activeDays: activeDays, now: now, calendar: calendar)
    }

    @Test("Friday: four days kept, today to do, the weekend to come")
    func friday() throws {
        // Friday 18 December 2026, every day active.
        let now = try day(18, hour: 10)
        let all = Set(Weekday.allCases)
        let strip = makeStrip(now: now, minutes: [40, 31, 30, 55, 12], activeDays: all)

        #expect(strip.days.map(\.state) == [.kept, .kept, .kept, .kept, .today, .upcoming, .upcoming])
        #expect(strip.days.map(\.isToday) == [false, false, false, false, true, false, false])
        #expect(try strip.days.first?.date == day(14))
        #expect(try strip.days.last?.date == day(20))
        #expect(strip.keptDays == 4)
        #expect(strip.plannedDays == 7)
    }

    @Test("A missed day and a rest day read apart; only active days count")
    func missedAndRest() throws {
        // Thursday 17 December, a work week.
        let now = try day(17, hour: 20)
        let week = Weekday.workWeek
        let strip = makeStrip(now: now, minutes: [45, 5, 30, 35], activeDays: week)

        #expect(strip.days.map(\.state) == [.kept, .missed, .kept, .kept, .upcoming, .upcoming, .upcoming])
        #expect(strip.days[3].isToday)
        #expect(strip.keptDays == 3)
        // Monday to Friday: the weekend is not counted.
        #expect(strip.plannedDays == 5)
    }

    @Test("A rest day gone by is rest, even with some minutes")
    func restDay() throws {
        // Sunday 20 December, a work week: the whole week is lived.
        let now = try day(20, hour: 9)
        let week = Weekday.workWeek
        let strip = makeStrip(now: now, minutes: [30, 30, 30, 30, 30, 50, 0], activeDays: week)

        #expect(strip.days.map(\.state) == [.kept, .kept, .kept, .kept, .kept, .rest, .today])
        #expect(strip.keptDays == 5)
        #expect(strip.plannedDays == 5)
    }

    @Test("Monday: today's goal reached is kept, and still today")
    func mondayKept() throws {
        let now = try day(14, hour: 19)
        let all = Set(Weekday.allCases)
        let strip = makeStrip(now: now, minutes: [32], activeDays: all)

        #expect(strip.days.count == 7)
        #expect(strip.days.first?.state == .kept)
        #expect(strip.days.first?.isToday == true)
        #expect(strip.keptDays == 1)
    }

    @Test("No active day set means every day, as in the Bilan")
    func noActiveDays() throws {
        let now = try day(16, hour: 12)
        let week = recap(now: now, minutes: [0, 0, 0], activeDays: Set(Weekday.allCases))
        let strip = WeekStrip(recap: week, activeDays: [], now: now, calendar: calendar)

        #expect(strip.days.map(\.state) == [.missed, .missed, .today, .upcoming, .upcoming, .upcoming, .upcoming])
        #expect(strip.plannedDays == 7)
    }

    @Test("The weekday shortened, capitalised, without its period")
    func weekdayShortText() throws {
        let monday = try day(14, hour: 12)
        #expect(monday.weekdayShortText(locale: Locale(identifier: "fr_FR")) == "Lun")
        #expect(monday.weekdayShortText(locale: Locale(identifier: "en_US")) == "Mon")
    }
}

/// The last outing's illustration (#1415) follows the sport it was.
@Suite("Panorama sport")
struct PanoramaSportTests {
    private func workout(_ activity: RecordedActivity, minutes: Double, legs: [WorkoutSummary] = []) -> WorkoutSummary {
        WorkoutSummary(
            id: UUID(),
            startedAt: Date(timeIntervalSinceReferenceDate: 0),
            endedAt: Date(timeIntervalSinceReferenceDate: minutes * 60),
            durationSeconds: minutes * 60,
            distanceKm: 0,
            activeCalories: 0,
            sourceName: "Foulée",
            activity: activity,
            legs: legs
        )
    }

    @Test("A ride is a ride")
    func ride() {
        #expect(workout(.cycling, minutes: 68).panoramaSport == .cycling)
    }

    @Test("An outing that changed sport shows the leg done longest")
    func longestLeg() {
        let outing = workout(.walking, minutes: 50, legs: [
            workout(.walking, minutes: 10),
            workout(.running, minutes: 30),
            workout(.walking, minutes: 10)
        ])
        #expect(outing.panoramaSport == .running)
    }

    @Test("A sport Foulée cannot name has no illustration")
    func other() {
        #expect(workout(.other, minutes: 20).panoramaSport == nil)
    }
}
