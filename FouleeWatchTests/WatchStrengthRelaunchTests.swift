import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// A strength session through a crash (#1005).
@Suite("Watch strength sets through a crash")
struct WatchStrengthRelaunchTests {
    @Test("After a crash, the sets keep their exercise, reps and load")
    func relaunchKeepsDetails() async throws {
        let preferences = WatchStrengthTests.Preferences()
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.strength.preferences = preferences
        let start = stub.clock.now
        await store.start(activity: .strength)
        store.startSet()
        stub.clock.advance(by: 40)
        await store.finishSet()
        store.createExercise(named: "Presse à cuisses")
        store.enterSet(reps: 10, loadKilograms: 90)

        let relaunched = WorkoutHealthKitStub()
        relaunched.recoverable = RecoverableSession(
            activity: .strength, startedAt: start, elapsed: 60, segments: [DateInterval(start: start, duration: 40)]
        )
        let recovered = relaunched.makeStore()
        recovered.strength.preferences = preferences
        await recovered.recover()

        let set = try #require(recovered.strength.tracker?.sets.first)
        #expect(recovered.strength.tracker?.sets.count == 1)
        #expect(set.reps == 10)
        #expect(set.loadKilograms == 90)
        #expect(set.exercise.flatMap { recovered.strength.exerciseLibrary.exercise($0)?.name } == "Presse à cuisses")
    }

    @Test("A kept session of another start is ignored: the sets come from Santé")
    func relaunchIgnoresAnotherSession() async throws {
        let preferences = WatchStrengthTests.Preferences()
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.strength.preferences = preferences
        await store.start(activity: .strength)
        store.startSet()
        stub.clock.advance(by: 40)
        await store.finishSet()
        store.enterSet(reps: 10, loadKilograms: 90)

        let relaunched = WorkoutHealthKitStub()
        let other = stub.clock.now.addingTimeInterval(3_600)
        relaunched.recoverable = RecoverableSession(
            activity: .strength, startedAt: other, elapsed: 60, segments: [DateInterval(start: other, duration: 30)]
        )
        let recovered = relaunched.makeStore()
        recovered.strength.preferences = preferences
        await recovered.recover()

        let set = try #require(recovered.strength.tracker?.sets.first)
        #expect(set.start == other)
        #expect(set.reps == nil)
    }
}
