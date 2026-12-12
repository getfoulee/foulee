import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// The climb and descent of a watch outing, stamped on each leg (issues #535,
/// #564).
@Suite("Watch climb")
struct WatchClimbTests {
    @Test("A leg is stamped with what the outing climbed and descended while it ran")
    func stampedOnSave() async {
        let stub = WorkoutHealthKitStub()
        let climb = WatchClimbStore(source: .inert)
        let store = stub.makeStore(climb: climb)
        await store.start(activity: .walking)
        // Before the leg: the barometer's first reading.
        climb.record(.zero, at: stub.clock.now)
        stub.clock.advance(by: 600)
        climb.record(Elevation(ascent: 85.4, descent: 42), at: stub.clock.now)
        store.refreshActivityTotals(at: stub.clock.now)
        if case .active(let metrics) = store.state {
            #expect(metrics.climbMeters == 85.4)
            #expect(metrics.descentMeters == 42)
        } else {
            Issue.record("expected an active outing, got \(store.state)")
        }
        await store.stop()
        #expect(stub.climbs == [Elevation(ascent: 85.4, descent: 42)])
    }

    /// The phone reads no stamp as « not measured »: a flat outing, or a watch
    /// without a barometer, writes none rather than 0 m.
    @Test("Under a metre either way, no stamp")
    func flatOuting() async {
        let stub = WorkoutHealthKitStub()
        let climb = WatchClimbStore(source: .inert)
        let store = stub.makeStore(climb: climb)
        await store.start(activity: .walking)
        climb.record(Elevation(ascent: 0.4, descent: 0.6), at: stub.clock.now)
        await store.stop()
        #expect(stub.climbs.isEmpty)
        #expect(stub.finishCalls == 1)
    }

    @Test("The summary carries the climb after the distance, when there is one")
    func summaryFigures() {
        var metrics = WatchWorkoutMetrics.zero
        metrics.steps = 3_100
        metrics.distanceMeters = 2_400
        let flat = WatchFinishedView(metrics: metrics, saveFailed: false, errorMessage: nil, onRetry: {}, onDone: {})
        #expect(!flat.figuresText.contains("↑"))
        metrics.climbMeters = 119.6
        let hilly = WatchFinishedView(metrics: metrics, saveFailed: false, errorMessage: nil, onRetry: {}, onDone: {})
        #expect(hilly.figuresText.hasSuffix(" · ↑ 120 m"))
        metrics.descentMeters = 114.8
        let loop = WatchFinishedView(metrics: metrics, saveFailed: false, errorMessage: nil, onRetry: {}, onDone: {})
        #expect(loop.figuresText.hasSuffix(" · ↑ 120 m · ↓ 115 m"))
    }

    @Test("VoiceOver hears the summary in words, the climb included")
    func spokenSummary() {
        var metrics = WatchWorkoutMetrics.zero
        metrics.elapsed = 1_512
        metrics.steps = 3_100
        metrics.distanceMeters = 2_400
        metrics.climbMeters = 119.6
        let view = WatchFinishedView(metrics: metrics, saveFailed: false, errorMessage: nil, onRetry: {}, onDone: {})
        #expect(plain(view.summarySpokenText) == "25 minutes et 12 secondes, 3 100 pas, 2,4 kilomètres, 120 mètres de montée, "
            + "10 minutes et 30 secondes par kilomètre")
    }

    @Test("The summary says the pace, the calories and the average heart rate (#1022)")
    func effortLine() {
        var metrics = WatchWorkoutMetrics.zero
        metrics.elapsed = 1_512
        metrics.distanceMeters = 2_400
        metrics.activeCalories = 210
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        func leg(_ seconds: TimeInterval, rate: Double?) -> WatchWorkoutSegment {
            WatchWorkoutSegment(
                id: UUID(), activity: .walking, start: start, end: start.addingTimeInterval(seconds),
                steps: 0, distanceMeters: 0, activeCalories: 0, averageHeartRate: rate
            )
        }
        metrics.legs = [leg(600, rate: 120), leg(1_200, rate: 150), leg(300, rate: nil)]
        let view = WatchFinishedView(metrics: metrics, saveFailed: false, errorMessage: nil, onRetry: {}, onDone: {})
        #expect(plain(view.effortText) == "10'30\"/km · 210 kcal · 140 bpm moy.")

        metrics.activity = .strength
        metrics.legs = []
        let strength = WatchFinishedView(metrics: metrics, saveFailed: false, errorMessage: nil, onRetry: {}, onDone: {})
        #expect(plain(strength.effortText) == "210 kcal")
    }
}
