import Foundation
import Testing
@testable import FouleeDomain

/// What each kind of wake reads (#1585).
@Suite("Health wake")
struct HealthWakeTests {
    private let activity: Set<DayCounter> = [.steps, .minutes, .distance, .calories]

    @Test("A wake reads the counters it can have moved, and no other")
    func countersPerKind() {
        #expect(HealthWake.steps.counters == activity)
        #expect(HealthWake.workouts.counters == activity)
        #expect(HealthWake.water.counters == [.water])
        #expect(HealthWake.garmin.counters == [.steps, .minutes, .distance])
        #expect(HealthWake.refresh.counters == Set(DayCounter.allCases))
        #expect(HealthWake().counters.isEmpty)
    }

    @Test("Wakes merged into one pass read each counter once")
    func mergedKinds() {
        #expect(HealthWake.observers.counters == Set(DayCounter.allCases))
        #expect(HealthWake([.water, .garmin]).counters == [.steps, .minutes, .distance, .water])
    }

    @Test("In the foreground the observers leave the snapshot to the home")
    func foreground() {
        let wakes: HealthWake = [.steps, .water, .garmin]
        #expect(wakes.refreshingSnapshot(inForeground: false) == wakes)
        #expect(wakes.refreshingSnapshot(inForeground: true) == .garmin)
        #expect(HealthWake.observers.refreshingSnapshot(inForeground: true).isEmpty)
        #expect(HealthWake.refresh.refreshingSnapshot(inForeground: true) == .refresh)
    }
}
