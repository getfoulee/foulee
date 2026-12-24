import Foundation
import Testing
@testable import FouleeDomain

/// A history held and two days read again give what a whole read gives
/// (#740, #1583), on the days the clocks change too.
@Suite("History patch")
struct HistoryPatchTests {
    typealias Zone = CalendarsTests.Zone

    /// What Santé holds: Apple's minutes by day and the sessions.
    private struct Health {
        var apple: [Date: Int] = [:]
        var workouts: [ActiveMinutes.WorkoutInterval] = []

        /// The minutes of the last `daysBack` days, as `mergedDailyMinutes` reads them.
        func read(_ daysBack: Int, at now: Date, calendar: Calendar) throws -> [DailyMinutes] {
            let window = try #require(calendar.recentDays(daysBack, endingOn: now))
            return ActiveMinutes.mergedDailyMinutes(over: window, appleMinutesByDay: apple, workouts: workouts, calendar: calendar)
        }
    }

    private static func workout(_ start: Date, minutes: Double = 30) -> WorkoutSummary {
        WorkoutSummary(
            id: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(minutes * 60),
            durationSeconds: minutes * 60,
            distanceKm: 2,
            activeCalories: 120,
            sourceName: "Foulée"
        )
    }

    @Test("Two days read again over a history held equal a whole read", arguments: CalendarsTests.zones)
    func minutesEqualAWholeRead(zone: Zone) throws {
        let calendar = try zone.calendar()
        // Today walks across the change of time: before it, on it, after it.
        for today in -2...3 {
            let now = try zone.noon(today)
            var health = Health(apple: try Dictionary(uniqueKeysWithValues: ((today - 400)...(today - 1)).map { (try zone.start($0), 25) }))
            let held = try health.read(379, at: now, calendar: calendar)

            // Steps today, and a watch that syncs yesterday evening late.
            health.apple[try zone.start(today)] = 12
            health.apple[try zone.start(today - 1)] = 48
            let recent = try health.read(HistoryPatch.days, at: now, calendar: calendar)

            let patched = HistoryPatch.minutes(held, recent: recent, endingOn: now, calendar: calendar)
            #expect(patched == (try health.read(379, at: now, calendar: calendar)), "today is day \(today)")
            #expect(patched.count == 379, "today is day \(today)")
        }
    }

    @Test("A session across midnight is credited to both days", arguments: CalendarsTests.zones)
    func sessionAcrossMidnight(zone: Zone) throws {
        let calendar = try zone.calendar()
        for today in -1...2 {
            let now = try zone.noon(today)
            var health = Health()
            let held = try health.read(379, at: now, calendar: calendar)

            // From 40 minutes before today starts to 30 minutes after.
            let start = try zone.start(today).addingTimeInterval(-40 * 60)
            health.workouts = [ActiveMinutes.WorkoutInterval(start: start, duration: 70 * 60)]
            let recent = try health.read(HistoryPatch.days, at: now, calendar: calendar)

            let patched = HistoryPatch.minutes(held, recent: recent, endingOn: now, calendar: calendar)
            #expect(patched == (try health.read(379, at: now, calendar: calendar)), "today is day \(today)")
            #expect(patched.suffix(2).map(\.minutes) == [40, 30], "today is day \(today)")
        }
    }

    @Test("A sparse history keeps its older days and takes the recent ones")
    func sparseHistory() throws {
        let zone = Zone(identifier: "Europe/Paris", month: 6, day: 10)
        let calendar = try zone.calendar()
        let held = try zone.history(-5, through: -5) + zone.history(-1, through: -1, minutes: 10)
        let recent = try zone.history(0, through: 0, minutes: 31)

        let patched = HistoryPatch.minutes(held, recent: recent, endingOn: try zone.noon(0), calendar: calendar)

        #expect(patched == (try zone.history(-5, through: -5) + zone.history(0, through: 0, minutes: 31)))
    }

    @Test("The sessions of the last two days replace those held", arguments: CalendarsTests.zones)
    func workoutsEqualAWholeRead(zone: Zone) throws {
        let calendar = try zone.calendar()
        let now = try zone.noon(0)
        let older = Self.workout(try zone.noon(-3))
        let deleted = Self.workout(try zone.noon(-1))
        let kept = Self.workout(try zone.start(-1).addingTimeInterval(3_600))
        let added = Self.workout(try zone.start(0).addingTimeInterval(3_600))

        let patched = HistoryPatch.workouts([deleted, kept, older], recent: [added, kept], endingOn: now, calendar: calendar)

        #expect(patched == [added, kept, older])
    }

    @Test("A recap's inputs take the history and the recent sessions, and keep their series")
    func inputs() throws {
        let zone = Zone(identifier: "Europe/Paris", month: 3, day: 29)
        let calendar = try zone.calendar()
        let series = try (-2...0).map { MetricPoint(date: try zone.start($0), value: 100) }
        let older = Self.workout(try zone.noon(-2))
        let held = Recap.Inputs(
            minutes: try zone.history(-2, through: 0, minutes: 5),
            steps: series,
            distance: series,
            calories: series,
            workouts: [older]
        )
        let minutes = try zone.history(-2, through: 0, minutes: 30)
        let session = Self.workout(try zone.start(0).addingTimeInterval(7_200))

        let patched = held.patched(minutes: minutes, recentWorkouts: [session], at: try zone.noon(0), calendar: calendar)

        #expect(patched == Recap.Inputs(minutes: minutes, steps: series, distance: series, calories: series, workouts: [session, older]))
    }
}
