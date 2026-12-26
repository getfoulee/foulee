import Foundation
import Testing
@testable import FouleeDomain

/// The dates the snapshot carries beside its figures: when the counters were
/// read (`writtenAt`), when the forecast was written (`weatherAt`), and the
/// day a streak can still be vouched for.
@Suite("WidgetSnapshot: dates")
struct WidgetSnapshotDatesTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func date(_ hour: Int, _ minute: Int = 0, day: Int = 11) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: day, hour: hour, minute: minute))!
    }

    private func snapshot(day: Date?, writtenAt: Date? = nil, weatherAt: Date? = nil) -> WidgetSnapshot {
        WidgetSnapshot(
            steps: 4_200, stepsGoal: 6_000, minutes: 14, minutesGoal: 20,
            distanceKm: 3.1, calories: 180, streak: 12,
            day: day, weatherText: "8° · Pluie", weatherSky: .rain,
            writtenAt: writtenAt, weatherAt: weatherAt
        )
    }

    /// The app group as v1.74.1 wrote it, every key it knew and neither date:
    /// the widgets of an install that updates read this before the app runs.
    @Test("A snapshot stored by the build before the dates still decodes")
    func storedReferenceDecodes() throws {
        let json = """
        {"steps":4218,"stepsGoal":6000,"minutes":14,"minutesGoal":20,\
        "distanceKm":3.1,"calories":180,"streak":12,"streakIsAtLeast":false,\
        "waterML":750,"waterGoalML":2000,"hydrationEnabled":true,"hydrationGlassML":250,\
        "day":819244800,"floorSteps":0,"floorMinutes":0,"floorDistanceKm":0,\
        "activityMode":"walking","walkWindowMinutes":750,"weatherText":"8° · Pluie",\
        "weatherSky":"rain","startActivity":"walking"}
        """
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: Data(json.utf8))
        #expect(decoded.steps == 4_218)
        #expect(decoded.minutes == 14)
        #expect(decoded.streak == 12)
        #expect(decoded.waterML == 750)
        #expect(decoded.day == Date(timeIntervalSinceReferenceDate: 819_244_800))
        #expect(decoded.floorSteps == 0)
        #expect(decoded.walkWindowMinutes == 750)
        #expect(decoded.weatherText == "8° · Pluie")
        #expect(decoded.weatherSky == .rain)
        #expect(decoded.startActivity == .walking)
        #expect(decoded.writtenAt == nil)
        #expect(decoded.weatherAt == nil)
        #expect(decoded.streakDay == nil)
        // Its forecast has no date: it is not shown.
        #expect(decoded.currentWeather(at: Date(timeIntervalSinceReferenceDate: 819_250_000)) == nil)
    }

    @Test("The dates survive the round trip, and an unreadable one is no date")
    func roundTrip() throws {
        let written = snapshot(day: date(0), writtenAt: date(9, 40), weatherAt: date(9, 41))
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(written))
        #expect(decoded == written)
        let json = """
        {"steps":1200,"stepsGoal":6000,"minutes":8,"minutesGoal":20,\
        "distanceKm":0.9,"calories":55,"streak":3,"writtenAt":"hier","weatherAt":true}
        """
        let odd = try JSONDecoder().decode(WidgetSnapshot.self, from: Data(json.utf8))
        #expect(odd.steps == 1_200)
        #expect(odd.writtenAt == nil)
        #expect(odd.weatherAt == nil)
    }

    @Test("A read of the steps dates the counters, a refused one keeps their date")
    func liveReadDatesTheCounters() {
        let stored = snapshot(day: date(0), writtenAt: date(9, 40))
        let read = stored.mergingLiveCounters(
            steps: 4_300, minutes: 15, distanceKm: 3.2, calories: 190, waterML: 0, readAt: date(12, 5)
        )
        #expect(read.writtenAt == date(12, 5))
        let refused = stored.mergingLiveCounters(
            steps: nil, minutes: nil, distanceKm: nil, calories: nil, waterML: nil, readAt: date(12, 5)
        )
        #expect(refused.writtenAt == date(9, 40))
        #expect(refused.steps == 4_200)
    }

    @Test("A read of the water alone leaves the counters' date")
    func waterReadKeepsTheDate() {
        let stored = snapshot(day: date(0), writtenAt: date(9, 40))
        let read = stored.mergingLiveCounters(
            steps: nil, minutes: nil, distanceKm: nil, calories: nil, waterML: 500, readAt: date(12, 5)
        )
        #expect(read.waterML == 500)
        #expect(read.writtenAt == date(9, 40))
    }

    @Test("Yesterday's snapshot is zeros known since midnight")
    func zeroedDayIsDatedMidnight() {
        let zeroed = snapshot(day: date(0), writtenAt: date(21, 10)).zeroedIfStale(today: date(0, day: 12))
        #expect(zeroed.steps == 0)
        #expect(zeroed.writtenAt == date(0, day: 12))
    }

    @Test("The same figures read again are unchanged, whatever their dates")
    func datesAloneChangeNothing() {
        let stored = snapshot(day: date(0), writtenAt: date(9, 40), weatherAt: date(9, 40))
        let again = snapshot(day: nil, writtenAt: date(10, 0), weatherAt: date(10, 0))
        #expect(again.isUnchanged(from: stored, today: date(0)))
        var moved = again
        moved.steps += 1
        #expect(!moved.isUnchanged(from: stored, today: date(0)))
    }

    @Test("A forecast is shown for two hours, and never without its date")
    func weatherExpires() throws {
        let dated = snapshot(day: date(0), weatherAt: date(8))
        let shown = try #require(dated.currentWeather(at: date(9, 59)))
        #expect(shown.text == "8° · Pluie")
        #expect(shown.sky == .rain)
        #expect(dated.currentWeather(at: date(10)) == nil)
        #expect(snapshot(day: date(0)).currentWeather(at: date(8)) == nil)
    }

    @Test("A streak is vouched for today and tomorrow, not after a day nobody counted")
    func streakAgainstTheDay() {
        let written = snapshot(day: date(0))
        #expect(written.knownStreak(on: date(0), calendar: calendar) == 12)
        #expect(written.knownStreak(on: date(0, day: 12), calendar: calendar) == 12)
        #expect(written.knownStreak(on: date(0, day: 13), calendar: calendar) == nil)
        #expect(snapshot(day: nil).knownStreak(on: date(0), calendar: calendar) == nil)
    }

    @Test("A streak counted the day before is vouched for, where the day has no midnight too (#1723)", arguments: CalendarsTests.zones)
    func streakAcrossTheClockChange(zone: CalendarsTests.Zone) throws {
        let calendar = try zone.calendar()
        for offset in -1...1 {
            let counted = snapshot(day: try zone.start(offset - 1))
            #expect(counted.knownStreak(on: try zone.start(offset), calendar: calendar) == 12)
            #expect(counted.knownStreak(on: try zone.start(offset + 1), calendar: calendar) == nil)
        }
    }

    @Test("A write that counted no streak leaves the streak's day where it was (#1723)")
    func streakDayOutlivesOtherWrites() throws {
        // Counted on the 11th, by a build from before the streak had its day.
        let counted = snapshot(day: date(0))
        // A glass of water on the 12th writes the snapshot again.
        let rewritten = counted.stamped(for: date(0, day: 12))
        #expect(rewritten.day == date(0, day: 12))
        #expect(rewritten.streakDay == date(0))
        #expect(rewritten.knownStreak(on: date(0, day: 12), calendar: calendar) == 12)
        #expect(rewritten.knownStreak(on: date(0, day: 13), calendar: calendar) == nil)

        // Counted again on the 13th: vouched for on the 14th, and stored.
        var recounted = rewritten
        recounted.streakDay = date(0, day: 13)
        let stored = try JSONDecoder().decode(
            WidgetSnapshot.self,
            from: try JSONEncoder().encode(recounted.stamped(for: date(0, day: 13)))
        )
        #expect(stored.streakDay == date(0, day: 13))
        #expect(stored.knownStreak(on: date(0, day: 14), calendar: calendar) == 12)
        #expect(stored.knownStreak(on: date(0, day: 15), calendar: calendar) == nil)
    }

    @Test("A counter that moved is told from a date that did")
    func countersMoved() {
        let stored = snapshot(day: date(0), writtenAt: date(9, 40))
        var later = stored
        later.writtenAt = date(10)
        later.waterML = 500
        #expect(!WidgetSnapshot.countersMoved(from: stored, to: later))
        later.minutes += 1
        #expect(WidgetSnapshot.countersMoved(from: stored, to: later))
        #expect(WidgetSnapshot.countersMoved(from: nil, to: stored))
        #expect(!WidgetSnapshot.countersMoved(from: nil, to: nil))
    }
}
