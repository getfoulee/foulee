import FouleeDomain
import Foundation
import Testing

struct PendingWalkTrackerTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .current
        return calendar
    }()

    /// 2024-05-28 at noon in Paris.
    private static let noon = Date(timeIntervalSince1970: 1_716_890_400)

    private static func metrics(steps: Int, distanceKm: Double = 0) -> HealthMetrics {
        HealthMetrics(steps: steps, distanceKm: distanceKm, activeMinutes: 12, activeCalories: 90)
    }

    /// A tracker whose last read measured `steps` at noon, then a walk of
    /// 1 500 steps and 1.2 km started and finished.
    private static func afterWalk(baseline steps: Int = 4_000) -> PendingWalkTracker {
        var tracker = PendingWalkTracker()
        tracker.measured(metrics(steps: steps, distanceKm: 3), now: noon, calendar: calendar)
        tracker.walkWillStart(goalDay: nil, now: noon, calendar: calendar)
        tracker.walkFinished(steps: 1_500, distanceKm: 1.2, now: noon.addingTimeInterval(1_200), calendar: calendar)
        return tracker
    }

    @Test func theWalkLandsOnTheMeasuredBaseline() throws {
        let floor = try #require(Self.afterWalk().floor)
        #expect(floor.steps == 5_500)
        #expect(abs(floor.distanceKm - 4.2) < 0.0001)
    }

    @Test func theOverlayLiftsOnlyStepsAndDistance() {
        let shown = Self.afterWalk().overlaid(Self.metrics(steps: 4_100, distanceKm: 3.1))
        #expect(shown.steps == 5_500)
        #expect(abs(shown.distanceKm - 4.2) < 0.0001)
        #expect(shown.activeMinutes == 12)
        #expect(shown.activeCalories == 90)
    }

    @Test func aBaselineFromAnotherDayCountsAsZero() throws {
        var tracker = PendingWalkTracker()
        let yesterday = Self.noon.addingTimeInterval(-86_400)
        tracker.measured(Self.metrics(steps: 9_000), now: yesterday, calendar: Self.calendar)
        tracker.walkWillStart(goalDay: nil, now: Self.noon, calendar: Self.calendar)
        tracker.walkFinished(steps: 1_500, distanceKm: 1.2, now: Self.noon, calendar: Self.calendar)
        #expect(try #require(tracker.floor).steps == 1_500)
    }

    @Test func aRefusedReadKeepsTheBaselineAndTheOverlay() throws {
        var tracker = Self.afterWalk()
        tracker.measured(nil, now: Self.noon.addingTimeInterval(1_300), calendar: Self.calendar)
        #expect(try #require(tracker.floor).steps == 5_500)
    }

    @Test func healthKitCatchingUpWithinTheToleranceDropsTheOverlay() {
        var tracker = Self.afterWalk()
        // 5 500 − max(50, 5 500 / 50) = 5 390.
        tracker.measured(Self.metrics(steps: 5_390), now: Self.noon.addingTimeInterval(1_300), calendar: Self.calendar)
        #expect(tracker.floor == nil)
    }

    @Test func healthKitStillBehindKeepsTheOverlay() {
        var tracker = Self.afterWalk()
        tracker.measured(Self.metrics(steps: 5_389), now: Self.noon.addingTimeInterval(1_300), calendar: Self.calendar)
        #expect(tracker.floor != nil)
    }

    @Test func theOverlayExpiresAfterAnHourEvenUnmeasured() {
        var tracker = Self.afterWalk()
        tracker.measured(nil, now: Self.noon.addingTimeInterval(1_200 + 3_600), calendar: Self.calendar)
        #expect(tracker.floor == nil)
    }

    @Test func theOverlayEndsWithItsDayBeforeItsHour() {
        var tracker = PendingWalkTracker()
        let evening = Self.calendar.startOfDay(for: Self.noon).addingTimeInterval(23.5 * 3_600)
        tracker.walkWillStart(goalDay: nil, now: evening, calendar: Self.calendar)
        tracker.walkFinished(steps: 1_500, distanceKm: 1.2, now: evening, calendar: Self.calendar)
        var sameDay = tracker
        sameDay.measured(nil, now: evening.addingTimeInterval(20 * 60), calendar: Self.calendar)
        #expect(sameDay.floor != nil)

        tracker.measured(nil, now: evening.addingTimeInterval(35 * 60), calendar: Self.calendar)
        #expect(tracker.floor == nil)
    }

    @Test func theGoalDayIsTheOneGivenAtTheStart() {
        var tracker = PendingWalkTracker()
        let day = FinishedOutingGoal.Day(minutes: 12, goal: 30, streak: 4)
        tracker.walkWillStart(goalDay: day, now: Self.noon, calendar: Self.calendar)
        #expect(tracker.goalDay == day)
    }
}
