import Foundation
import Testing
@testable import FouleeDomain

/// Calendar days where the clocks change, zone by zone (#1561).
///
/// In Cairo, Santiago, Beirut, Havana and the Azores the clocks go forward at
/// midnight: that day starts at 01:00, and a day reached by adding days to a
/// midnight is no longer the key the minutes are stored under. Paris changes
/// at 02:00 and Phoenix never does: they pin the ordinary case. Each case is
/// a day of 2026 around which the tests walk; were a country to drop its
/// summer time, its case would only stop exercising the skipped midnight.
@Suite("Calendars")
struct CalendarsTests {
    struct Zone: Sendable, CustomTestStringConvertible {
        let identifier: String
        let month: Int
        let day: Int

        var testDescription: String { "\(identifier), \(day)/\(month)/2026" }

        func calendar() throws -> Calendar {
            var calendar = Calendar.iso8601Monday
            calendar.timeZone = try #require(TimeZone(identifier: identifier))
            return calendar
        }

        /// Noon, `offset` days from the case's day.
        func noon(_ offset: Int) throws -> Date {
            try #require(try calendar().date(from: DateComponents(year: 2026, month: month, day: day + offset, hour: 12)))
        }

        /// The start of the day `offset` days from the case's day.
        func start(_ offset: Int) throws -> Date {
            try calendar().startOfDay(for: try noon(offset))
        }

        /// One entry per day from `first` through `last`, keyed as HealthKit's
        /// daily buckets are: by the day's start.
        func history(_ first: Int, through last: Int, minutes: Int = 25) throws -> [DailyMinutes] {
            try (first...last).map { DailyMinutes(date: try start($0), minutes: minutes) }
        }
    }

    static let zones = [
        Zone(identifier: "Europe/Paris", month: 3, day: 29),
        Zone(identifier: "Europe/Paris", month: 10, day: 25),
        Zone(identifier: "Africa/Cairo", month: 4, day: 24),
        Zone(identifier: "Africa/Cairo", month: 10, day: 30),
        Zone(identifier: "America/Santiago", month: 9, day: 6),
        Zone(identifier: "America/Santiago", month: 4, day: 5),
        Zone(identifier: "America/Phoenix", month: 3, day: 8),
        Zone(identifier: "Asia/Beirut", month: 3, day: 29),
        Zone(identifier: "Atlantic/Azores", month: 3, day: 29),
        Zone(identifier: "America/Havana", month: 3, day: 8),
    ]

    private static let everyDay = Set(Weekday.allCases)

    /// Whether `days` are day starts that follow one another. The next day is
    /// found 36 hours after a day's start, never by adding a day to it.
    private func isRun(_ days: [Date], calendar: Calendar) -> Bool {
        days.allSatisfy { $0 == calendar.startOfDay(for: $0) }
            && zip(days, days.dropFirst()).allSatisfy { calendar.startOfDay(for: $0.addingTimeInterval(36 * 3_600)) == $1 }
    }

    // MARK: - Days

    @Test("Days are walked from start to start, the day without a midnight included", arguments: zones)
    func days(zone: Zone) throws {
        let calendar = try zone.calendar()
        let days = calendar.days(from: try zone.noon(-10), to: try zone.start(11))
        #expect(days == (try (-10...10).map { try zone.start($0) }))
        #expect(calendar.days(from: try zone.noon(0), to: try zone.start(0)).isEmpty)
        for from in -3...3 {
            for offset in -10...10 {
                #expect(calendar.startOfDay(offset, daysFrom: try zone.noon(from)) == (try zone.start(from + offset)))
                #expect(calendar.startOfDay(offset, daysFrom: try zone.start(from)) == (try zone.start(from + offset)))
            }
        }
    }

    @Test("Each of the last days holds its minutes, and the streak counts them all", arguments: zones)
    func dailyMinutes(zone: Zone) throws {
        let calendar = try zone.calendar()
        for today in -1...10 {
            let window = try #require(calendar.recentDays(30, endingOn: try zone.noon(today)))
            let offsets = (today - 29)...today
            // A 30-minute outing at noon every day, and Apple minutes on the
            // odd days only.
            let workouts = try offsets.map { ActiveMinutes.WorkoutInterval(start: try zone.noon($0), duration: 30 * 60) }
            let apple = try Dictionary(uniqueKeysWithValues: offsets.filter { $0 % 2 != 0 }.map { (try zone.start($0), 40) })
            let minutes = ActiveMinutes.mergedDailyMinutes(
                over: window, appleMinutesByDay: apple, workouts: workouts, calendar: calendar
            )
            #expect(minutes.map(\.date) == (try offsets.map { try zone.start($0) }), "day \(today)")
            #expect(minutes.map(\.minutes) == offsets.map { $0 % 2 != 0 ? 40 : 30 }, "day \(today)")
            let streak = StreakCalculator.current(history: minutes, goalMinutes: 20, today: try zone.noon(today), calendar: calendar)
            #expect(streak == 30, "day \(today)")
        }
    }

    @Test("A day neither source knows reads zero", arguments: zones)
    func emptyDays(zone: Zone) throws {
        let calendar = try zone.calendar()
        let window = try #require(calendar.recentDays(7, endingOn: try zone.noon(3)))
        let minutes = ActiveMinutes.mergedDailyMinutes(over: window, appleMinutesByDay: [:], workouts: [], calendar: calendar)
        #expect(minutes == (try (-3...3).map { DailyMinutes(date: try zone.start($0), minutes: 0) }))
    }

    // MARK: - Streak

    @Test("A streak runs through the change of time, whatever day today is", arguments: zones)
    func streak(zone: Zone) throws {
        let calendar = try zone.calendar()
        for today in -3...12 {
            let history = try zone.history(-20, through: today)
            let current = StreakCalculator.current(history: history, goalMinutes: 20, today: try zone.noon(today), calendar: calendar)
            #expect(current == today + 21, "today is day \(today)")
            #expect(StreakCalculator.best(history: history, goalMinutes: 20, calendar: calendar) == today + 21, "today is day \(today)")
        }
    }

    @Test("A missed day still ends the streak there", arguments: zones)
    func missedDay(zone: Zone) throws {
        let calendar = try zone.calendar()
        let history = try zone.history(-20, through: -2) + zone.history(-1, through: -1, minutes: 5) + zone.history(0, through: 6)
        #expect(StreakCalculator.current(history: history, goalMinutes: 20, today: try zone.noon(6), calendar: calendar) == 7)
        #expect(StreakCalculator.best(history: history, goalMinutes: 20, calendar: calendar) == 19)
    }

    @Test("A streak that reaches the first shared day is « at least » that long", arguments: zones)
    func limitedHistory(zone: Zone) throws {
        let reaches = StreakCalculator.reachesHistoryStart(
            history: try zone.history(-20, through: 5), goalMinutes: 20, activeDays: Self.everyDay,
            today: try zone.noon(5), readsFrom: try zone.noon(-20), calendar: try zone.calendar()
        )
        #expect(reaches)
    }

    @Test("The year in review counts every day once", arguments: zones)
    func summary(zone: Zone) throws {
        let summary = StreakSummary.make(
            history: try zone.history(-20, through: 10), goalMinutes: 20, activeDays: Self.everyDay,
            today: try zone.noon(10), calendar: try zone.calendar()
        )
        #expect(summary.current == 31)
        #expect(summary.best == 31)
        #expect(summary.walks == 31)
        #expect(summary.minutes == 31 * 25)
    }

    // MARK: - Bilan

    @Test("The period in progress ends at tomorrow's start and lists day starts", arguments: zones)
    func periodInProgress(zone: Zone) throws {
        let calendar = try zone.calendar()
        for today in -8...8 {
            for kind in [RecapPeriod.Kind.week, .month] {
                let period = RecapPeriod.current(kind, at: try zone.noon(today), calendar: calendar)
                let days = period.days(calendar: calendar)
                let toCome = period.daysToCome(calendar: calendar)
                #expect(period.end == (try zone.start(today + 1)), "\(kind), day \(today)")
                #expect(days.last == (try zone.start(today)), "\(kind), day \(today)")
                #expect(isRun(days + toCome, calendar: calendar), "\(kind), day \(today)")
                if kind == .week { #expect(days.count + toCome.count == 7, "day \(today)") }
            }
        }
    }

    @Test("A whole week or month lists each of its days, as day starts", arguments: zones)
    func wholePeriod(zone: Zone) throws {
        let calendar = try zone.calendar()
        let week = RecapPeriod.containing(try zone.noon(0), .week, calendar: calendar)
        let month = RecapPeriod.containing(try zone.noon(0), .month, calendar: calendar)
        #expect(week.days(calendar: calendar).count == 7)
        #expect(isRun(week.days(calendar: calendar), calendar: calendar))
        #expect(month.days(calendar: calendar).count == calendar.range(of: .day, in: .month, for: try zone.noon(0))?.count)
        #expect(isRun(month.days(calendar: calendar), calendar: calendar))
        #expect(week.days(calendar: calendar).contains(try zone.start(0)))
    }

    @Test("The period compared with starts and ends on day starts, with as many days", arguments: zones)
    func comparedPeriod(zone: Zone) throws {
        let calendar = try zone.calendar()
        for today in -8...8 {
            let week = RecapPeriod.current(.week, at: try zone.noon(today), calendar: calendar)
            let before = week.previous(calendar: calendar)
            #expect(before.start == calendar.startOfDay(for: before.start), "day \(today)")
            #expect(before.end == calendar.startOfDay(for: before.end), "day \(today)")
            #expect(before.days(calendar: calendar).count == week.days(calendar: calendar).count, "day \(today)")
            #expect(before.end == (try zone.start(today - 6)), "day \(today)")

            let month = RecapPeriod.current(.month, at: try zone.noon(today), calendar: calendar)
            let monthBefore = month.previous(calendar: calendar)
            #expect(monthBefore.end == calendar.startOfDay(for: monthBefore.end), "day \(today)")
            #expect(isRun(monthBefore.days(calendar: calendar), calendar: calendar), "day \(today)")
            if !month.daysToCome(calendar: calendar).isEmpty {
                #expect(monthBefore.days(calendar: calendar).count <= month.days(calendar: calendar).count, "day \(today)")
            }
        }
    }

    // MARK: - Windows

    @Test("The last days start and end on day starts", arguments: zones)
    func recentDays(zone: Zone) throws {
        let calendar = try zone.calendar()
        for today in -2...10 {
            let window = try #require(calendar.recentDays(14, endingOn: try zone.noon(today)))
            #expect(window.lowerBound == (try zone.start(today - 13)), "day \(today)")
            #expect(window.upperBound == (try zone.start(today + 1)), "day \(today)")
        }
    }

    @Test("The week is seven day starts, Monday first", arguments: zones)
    func isoWeek(zone: Zone) throws {
        let calendar = try zone.calendar()
        for today in -7...7 {
            let days = ISOWeek.days(containing: try zone.noon(today), calendar: calendar)
            #expect(days.count == 7, "day \(today)")
            #expect(isRun(days, calendar: calendar), "day \(today)")
            #expect(days.contains(try zone.start(today)), "day \(today)")
            #expect(days.first.map { calendar.component(.weekday, from: $0) } == 2, "day \(today)")
        }
    }

    @Test("The widgets' next midnight is tomorrow's start", arguments: zones)
    func nextMidnight(zone: Zone) throws {
        let calendar = try zone.calendar()
        for today in -1...1 {
            #expect(WidgetRefresh.nextMidnight(after: try zone.noon(today), calendar: calendar) == (try zone.start(today + 1)))
        }
    }
}
