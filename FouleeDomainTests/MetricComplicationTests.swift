import Foundation
import Testing
@testable import FouleeDomain

/// The watch « Statistique » complication (#774): its figure goes through the
/// widget projection and back, and its gauge follows the iPhone's goals.
@Suite struct MetricComplicationTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: 11, hour: hour, minute: minute))!
    }

    private func projected(_ metric: MetricID, value: Double, goal: Double) -> [Double] {
        let now = date(10, 3)
        return WidgetTimelineBuilder.projectedValues(
            counters: metric.complicationCounters(value: value, goal: goal),
            now: now, nextRefresh: date(10, 10),
            nextMidnight: WidgetRefresh.nextMidnight(after: now, calendar: calendar),
            calendar: calendar
        )
        .map { metric.value(at: $0) }
    }

    /// 4 523 m of walking reads back as « 4,5 km », as in the watch app.
    @Test func distanceReadsInKilometres() throws {
        let values = projected(.distance, value: 4.523, goal: 0)
        let first = try #require(values.first)
        #expect(MetricID.distance.formattedWithUnit(first) == "4,5 km")
        #expect(values.allSatisfy { $0 == 4.523 })
    }

    @Test func eachMetricComesBackFromItsOwnSlot() throws {
        for metric in MetricID.allCases {
            let first = try #require(projected(metric, value: 42, goal: 100).first)
            #expect(first == 42, "\(metric)")
        }
    }

    @Test func gaugeFollowsTheSyncedGoals() {
        let payload = WatchSyncPayload(streak: 3, minutesGoal: 45, stepsGoal: 9_000)
        #expect(MetricID.steps.gaugeGoal(syncedFrom: payload) == 9_000)
        #expect(MetricID.minutes.gaugeGoal(syncedFrom: payload) == 45)
    }

    @Test func gaugeFallsBackToTheDefaultsBeforeTheFirstSync() {
        #expect(MetricID.steps.gaugeGoal(syncedFrom: nil) == Double(WatchSyncPayload.defaultStepsGoal))
        #expect(MetricID.minutes.gaugeGoal(syncedFrom: nil) == Double(WatchSyncPayload.defaultMinutesGoal))
    }

    @Test func distanceAndCaloriesHaveNoGauge() {
        let payload = WatchSyncPayload(streak: 0, minutesGoal: 45, stepsGoal: 9_000)
        #expect(MetricID.distance.gaugeGoal(syncedFrom: payload) == 0)
        #expect(MetricID.calories.gaugeGoal(syncedFrom: payload) == 0)
    }
}
