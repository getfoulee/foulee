import Foundation
import Testing
@testable import FouleeDomain

@Suite struct CountersTimelineTests {
    /// Fixed UTC calendar so the hour math is deterministic on any machine.
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ hour: Int, _ minute: Int, day: Int = 11) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: day, hour: hour, minute: minute))!
    }

    private func snapshot(day: Date?) -> WidgetSnapshot {
        WidgetSnapshot(
            steps: 4_000, stepsGoal: 6_000, minutes: 15, minutesGoal: 20,
            distanceKm: 2.8, calories: 180, streak: 3,
            waterML: 900, waterGoalML: 2_000, hydrationEnabled: true, day: day
        )
    }

    @Test func aDaytimeTimelineIsNowThenTheMidnightReset() {
        let timeline = CountersTimeline.make(now: date(10, 3), today: 5, reset: 0, calendar: calendar)
        #expect(timeline.slots.map(\.date) == [date(10, 3), date(0, 0, day: 12)])
        #expect(timeline.slots.map(\.value) == [5, 0])
        #expect(timeline.slots.map(\.fetchedAt) == [date(10, 3), date(0, 0, day: 12)])
        #expect(timeline.reloadAt == date(10, 20))
    }

    @Test func aSpacedTimelineRepeatsTodayUntilTheReload() {
        let timeline = CountersTimeline.make(now: date(10, 3), today: 5, reset: 0, every: 15 * 60, calendar: calendar)
        #expect(timeline.slots.map(\.date) == [date(10, 3), date(10, 18), date(0, 0, day: 12)])
        #expect(timeline.slots.map(\.value) == [5, 5, 0])
    }

    @Test func anEveningTimelineShowsZerosFromMidnightToTheMorningReload() throws {
        let timeline = CountersTimeline.make(now: date(21, 10), today: 5, reset: 0, every: 15 * 60, calendar: calendar)
        let midnight = date(0, 0, day: 12)
        #expect(timeline.reloadAt == date(8, 0, day: 12))
        #expect(timeline.slots.map(\.date) == timeline.slots.map(\.date).sorted())
        #expect(timeline.slots.filter { $0.date < midnight }.allSatisfy { $0.value == 5 && $0.fetchedAt == date(21, 10) })
        let afterMidnight = timeline.slots.filter { $0.date >= midnight }
        #expect(afterMidnight.first?.date == midnight)
        #expect(try #require(afterMidnight.last).date == date(7, 45, day: 12))
        #expect(afterMidnight.allSatisfy { $0.value == 0 && $0.fetchedAt == midnight })
    }

    @Test func aSnapshotKeepsItsGoalsAndLosesItsCountersAtMidnight() throws {
        let today = snapshot(day: date(0, 0))
        let timeline = CountersTimeline.make(now: date(21, 10), snapshot: today, calendar: calendar)
        #expect(timeline.slots.first?.value == today)
        let reset = try #require(timeline.slots.last)
        #expect(reset.date == date(0, 0, day: 12))
        #expect(reset.value.steps == 0)
        #expect(reset.value.minutes == 0)
        #expect(reset.value.waterML == 0)
        #expect(reset.value.minutesGoal == 20)
        #expect(reset.value.waterGoalML == 2_000)
        #expect(reset.value.streak == 3)
    }

    @Test func aSnapshotOfAnotherDayIsZeroedFromTheFirstSlot() {
        let timeline = CountersTimeline.make(now: date(0, 5, day: 12), snapshot: snapshot(day: date(0, 0)), calendar: calendar)
        #expect(timeline.slots.allSatisfy { $0.value.steps == 0 && $0.value.minutes == 0 })
    }

    @Test func aProjectedTimelineEndsOnZerosAtMidnight() throws {
        let counters = snapshot(day: date(0, 0)).counters
        let timeline = CountersTimeline.make(now: date(10, 3), projecting: counters, calendar: calendar)
        let projected = WidgetTimelineBuilder.projectedValues(
            counters: counters, now: date(10, 3), nextRefresh: date(10, 20),
            nextMidnight: date(0, 0, day: 12), calendar: calendar
        )
        #expect(timeline.slots.dropLast().map(\.value) == projected)
        #expect(timeline.slots.dropLast().allSatisfy { $0.fetchedAt == date(10, 3) })
        let reset = try #require(timeline.slots.last)
        #expect(reset.value == WidgetProjectedValue(date: date(0, 0, day: 12), steps: 0, minutes: 0, distanceKm: 0, calories: 0))
        #expect(reset.date == date(0, 0, day: 12))
        #expect(reset.fetchedAt == date(0, 0, day: 12))
        #expect(timeline.reloadAt == date(10, 20))
    }
}
