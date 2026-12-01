import FouleeDomain
import FouleeHealth
import Foundation
import HealthKit
import Testing
@testable import FouleeWatch

/// A day on the slopes (#755): the runs counted from the barometer.
@Suite("Snow sports on the watch")
struct WatchSnowSportsTests {
    private func shown(_ store: WatchWorkoutStore) -> WatchWorkoutMetrics? {
        guard case .active(let metrics) = store.state else { return nil }
        return metrics
    }

    @Test("A downhill day counts its runs from the descent, and is saved as downhill skiing")
    func downhillCountsRuns() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .downhillSkiing)
        #expect(stub.startedConfiguration?.activityType == .downhillSkiing)

        // Down 300 m, up a lift, down again.
        store.climb.record(Elevation(ascent: 0, descent: 300), at: stub.clock.now)
        store.climb.record(Elevation(ascent: 280, descent: 300), at: stub.clock.now)
        store.climb.record(Elevation(ascent: 280, descent: 560), at: stub.clock.now)
        store.refreshActivityTotals(at: stub.clock.now)

        let metrics = try #require(shown(store))
        #expect(metrics.runs == 2)
        #expect(metrics.descentMeters == 560)
    }

    @Test("Cross-country skiing and a walk count no runs")
    func noRuns() async throws {
        for activity in [SessionActivity.crossCountrySkiing, .walking] {
            let stub = WorkoutHealthKitStub()
            let store = stub.makeStore()
            await store.start(activity: activity)
            store.climb.record(Elevation(ascent: 0, descent: 300), at: stub.clock.now)
            store.refreshActivityTotals(at: stub.clock.now)
            #expect(try #require(shown(store)).runs == nil)
        }
    }

    @Test("Each slope sport sums its distance under its own type")
    func distanceTypes() {
        #expect(SportID.downhillSkiing.distanceTypeIdentifiers == [.distanceDownhillSnowSports])
        #expect(SportID.snowboarding.distanceTypeIdentifiers == [.distanceDownhillSnowSports])
        #expect(SportID.crossCountrySkiing.distanceTypeIdentifiers == [.distanceCrossCountrySkiing])
    }
}
