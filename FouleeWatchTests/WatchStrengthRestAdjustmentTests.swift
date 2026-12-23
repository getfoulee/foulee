import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// « −15 s », « +15 s » and « Passer » during a rest on the wrist (#1362).
@Suite("Watch strength rest adjustment")
struct WatchStrengthRestAdjustmentTests {
    /// A free session resting after a set of 45 s, with the standard rest.
    private func resting() async -> (WorkoutHealthKitStub, WatchWorkoutStore) {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.strength.preferences = WatchStrengthTests.Preferences()
        await store.start(activity: .strength)
        store.startSet()
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.takeRest()
        return (stub, store)
    }

    private func status(_ store: WatchWorkoutStore) -> StrengthStatus? {
        guard case .active(let metrics) = store.state else { return nil }
        return metrics.strength
    }

    @Test("« +15 s » moves the countdown and becomes the rest of the next sets")
    func lengthen() async throws {
        let (stub, store) = await resting()
        let setEnd = stub.clock.now
        stub.clock.advance(by: 20)
        store.adjustRest(by: 15)

        let status = try #require(status(store))
        #expect(status.restUntil == setEnd.addingTimeInterval(105))
        #expect(status.restSince == setEnd)
        #expect(status.rest == RestDuration(seconds: 105))
        #expect(RestDurationPreference.read(from: store.strength.preferences) == RestDuration(seconds: 105))
    }

    @Test("« −15 s » down to zero ends the rest, and no set starts on its own")
    func shortenToZero() async throws {
        let (stub, store) = await resting()
        stub.clock.advance(by: 80)
        store.adjustRest(by: -15)

        let status = try #require(status(store))
        #expect(status.restUntil == nil)
        #expect(status.readySince == stub.clock.now)
        #expect(status.setStartedAt == nil)
        #expect(stub.segments.count == 1)
    }

    @Test("« Passer » ends the rest now, and the next set waits for the person")
    func skip() async throws {
        let (stub, store) = await resting()
        stub.clock.advance(by: 20)
        store.endRest()

        let status = try #require(status(store))
        #expect(status.restUntil == nil)
        #expect(status.readySince == stub.clock.now)
        #expect(status.setStartedAt == nil)
        #expect(status.rest == RestDuration(seconds: 90), "skipping keeps the rest of the next sets")
    }

    @Test("Under a routine, the adjustment lasts this rest only")
    func routineKeepsItsRests() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.strength.preferences = WatchStrengthTests.Preferences()
        await store.start(activity: .strength)
        store.startRoutine(Routine(name: "Haut", content: .strength([
            RoutineExercise(exercise: StrengthExerciseID(rawValue: "squat"), sets: 2, reps: 8, loadKilograms: 60, restSeconds: 120)
        ])))
        store.startSet()
        stub.clock.advance(by: 40)
        await store.finishSet()
        let setEnd = stub.clock.now
        store.adjustRest(by: 15)

        #expect(try #require(status(store)).restUntil == setEnd.addingTimeInterval(135))
        #expect(RestDurationPreference.read(from: store.strength.preferences) == .standard)
    }
}
