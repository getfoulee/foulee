import Foundation
import Testing
@testable import FouleeDomain

/// The « Statistique » widget and watch complication (#774): the figure read
/// from the snapshot as measured, and the gauge following the iPhone's goals.
@Suite struct MetricComplicationTests {
    private let snapshot = WidgetSnapshot(
        steps: 8_240, stepsGoal: 10_000, minutes: 32, minutesGoal: 30,
        distanceKm: 4.523, calories: 310, streak: 3
    )

    /// 4 523 m of walking reads back as « 4,5 km », as in the watch app.
    @Test func distanceReadsInKilometres() {
        #expect(MetricID.distance.formattedWithUnit(MetricID.distance.value(in: snapshot)) == "4,5 km")
    }

    @Test func eachMetricReadsItsOwnCounter() {
        #expect(MetricID.steps.value(in: snapshot) == 8_240)
        #expect(MetricID.minutes.value(in: snapshot) == 32)
        #expect(MetricID.distance.value(in: snapshot) == 4.523)
        #expect(MetricID.calories.value(in: snapshot) == 310)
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
