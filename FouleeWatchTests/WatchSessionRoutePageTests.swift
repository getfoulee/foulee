import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// The « Plan » page, only for a sport that follows a route (#1021).
@Suite("Watch route page")
struct WatchSessionRoutePageTests {
    private let base = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func metrics(_ activity: SessionActivity, legs: [SessionActivity] = []) -> WatchWorkoutMetrics {
        var metrics = WatchWorkoutMetrics(elapsed: 600, steps: 0, distanceMeters: 0, activeCalories: 0)
        metrics.activity = activity
        metrics.legs = legs.map {
            WatchWorkoutSegment(id: UUID(), activity: $0, start: base, end: nil, steps: 0, distanceMeters: 0, activeCalories: 0)
        }
        return metrics
    }

    @Test("Strength, a pool and yoga have no « Plan » page", arguments: [SessionActivity.strength, .poolSwimming, .yoga])
    func noRoute(_ activity: SessionActivity) {
        #expect(!metrics(activity, legs: [activity]).showsRoute)
    }

    @Test("A walk, a ride and an open-water swim have one", arguments: [SessionActivity.walking, .cycling, .openWaterSwimming])
    func route(_ activity: SessionActivity) {
        #expect(metrics(activity, legs: [activity]).showsRoute)
    }

    @Test("A leg that followed a route keeps the page for the rest of the outing")
    func keptOnceShown() {
        #expect(metrics(.indoorRunning, legs: [.running, .indoorRunning]).showsRoute)
    }
}
