import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// Sets and rests of a strength session on the wrist (#876).
@Suite("Watch strength sets")
struct WatchStrengthTests {
    final class Preferences: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values[key] = nil }
    }

    /// A session of `activity`, its first set started unless `startingSet`
    /// is false.
    private func strength(
        _ activity: SessionActivity = .strength,
        startingSet: Bool = true
    ) async -> (WorkoutHealthKitStub, WatchWorkoutStore) {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.strengthPreferences = Preferences()
        await store.start(activity: activity)
        if startingSet { store.startSet() }
        return (stub, store)
    }

    private func status(_ store: WatchWorkoutStore) -> StrengthStatus? {
        guard case .active(let metrics) = store.state else { return nil }
        return metrics.strength
    }

    @Test("A strength session waits for its first set, with the standard rest")
    func starts() async throws {
        let (stub, store) = await strength(startingSet: false)
        let status = try #require(status(store))
        #expect(status.sets == 0)
        #expect(status.restUntil == nil)
        #expect(status.readySince == stub.clock.now)
        #expect(status.rest == .standard)
    }

    @Test("The set's own clock starts at « Commencer la série », not before")
    func setClock() async throws {
        let (stub, store) = await strength(startingSet: false)
        stub.clock.advance(by: 90)
        #expect(try #require(status(store)).setStartedAt == nil)
        store.startSet()
        #expect(try #require(status(store)).setStartedAt == stub.clock.now)
        await store.finishSet()
        #expect(try #require(status(store)).setStartedAt == nil)
    }

    @Test("No set is recorded before « Commencer la série »")
    func waitsForStart() async throws {
        let (stub, store) = await strength(startingSet: false)
        stub.clock.advance(by: 120)
        await store.finishSet()
        #expect(stub.segments.isEmpty)

        store.startSet()
        let started = stub.clock.now
        #expect(try #require(status(store)).readySince == nil)
        stub.clock.advance(by: 40)
        await store.finishSet()
        #expect(stub.segments == [DateInterval(start: started, duration: 40)])
    }

    @Test("Other sports have no sets")
    func otherSports() async {
        let (stub, store) = await strength(.running)
        await store.finishSet()
        #expect(status(store) == nil)
        #expect(stub.segments.isEmpty)
    }

    @Test("« Série terminée » marks the set in the workout, and « Repos » starts the rest")
    func finishSet() async throws {
        let (stub, store) = await strength()
        let start = stub.clock.now
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.takeRest()

        #expect(stub.segments == [DateInterval(start: start, end: stub.clock.now)])
        let status = try #require(status(store))
        #expect(status.sets == 1)
        #expect(status.restUntil == stub.clock.now.addingTimeInterval(90))
    }

    @Test("The rest ends on its own, and the next set waits for the person")
    func restEnds() async throws {
        let (stub, store) = await strength()
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.takeRest()
        let restEnd = stub.clock.now.addingTimeInterval(90)
        stub.clock.advance(by: 95)
        store.refreshNow()
        let waiting = try #require(status(store))
        #expect(waiting.restUntil == nil)
        #expect(waiting.readySince == restEnd)

        stub.clock.advance(by: 30)
        await store.finishSet()
        #expect(stub.segments.count == 1, "the walk to the machine is no set")

        store.startSet()
        let started = stub.clock.now
        stub.clock.advance(by: 30)
        await store.finishSet()
        #expect(stub.segments.last?.start == started)
        #expect(stub.segments.count == 2)
    }

    @Test("« Commencer la série » during the rest starts the next set at once")
    func skip() async throws {
        let (stub, store) = await strength()
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.takeRest()
        stub.clock.advance(by: 10)
        store.startSet()
        let skippedAt = stub.clock.now
        #expect(try #require(status(store)).restUntil == nil)

        stub.clock.advance(by: 20)
        await store.finishSet()
        #expect(stub.segments.last?.start == skippedAt)
    }

    @Test("« Autre exercice » skips the rest and carries the exercise's last set")
    func otherExercise() async throws {
        let (stub, store) = await strength()
        let chest = StrengthExerciseID(rawValue: "bench-press")
        let back = StrengthExerciseID(rawValue: "lat-pulldown")
        store.chooseExercise(chest)
        stub.clock.advance(by: 40)
        await store.finishSet()
        store.chooseExercise(chest)
        store.enterSet(reps: 10, loadKilograms: 40)
        #expect(try #require(status(store)).awaitsChoice)

        store.switchExercise(to: back)
        let waiting = try #require(status(store))
        #expect(waiting.restUntil == nil)
        #expect(waiting.awaitsChoice == false)
        #expect(waiting.isBetweenSets == false, "the figures come back, with « Commencer la série »")
        #expect(waiting.exerciseName == StrengthCatalog.exercise(back)?.name)

        store.startSet()
        stub.clock.advance(by: 40)
        await store.finishSet()
        store.switchExercise(to: chest)
        store.startSet()
        stub.clock.advance(by: 40)
        await store.finishSet()

        let sets = try #require(store.strength?.sets)
        #expect(sets.map(\.exercise) == [chest, back, chest])
        #expect(sets.last?.loadKilograms == 40)
        #expect(stub.segments.count == 3)
    }

    @Test("A tap during the rest or during a pause records nothing")
    func ignoredTaps() async throws {
        let (stub, store) = await strength()
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.takeRest()
        await store.finishSet()
        store.pause()
        store.startSet()
        await store.finishSet()
        #expect(stub.segments.count == 1)
        #expect(try #require(status(store)).restUntil != nil, "a pause starts no set")
    }

    @Test("The rest chosen is kept for the next sets")
    func chooseRest() async throws {
        let (stub, store) = await strength()
        store.chooseRest(RestDuration(seconds: 120))
        #expect(try #require(status(store)).rest.seconds == 120)
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.takeRest()
        #expect(try #require(status(store)).restUntil == stub.clock.now.addingTimeInterval(120))
    }

    @Test("A session picked up after a relaunch finds its sets")
    func recovery() async throws {
        let stub = WorkoutHealthKitStub()
        let start = stub.clock.now.addingTimeInterval(-600)
        let sets = [
            DateInterval(start: start, end: start.addingTimeInterval(40)),
            DateInterval(start: start.addingTimeInterval(130), end: start.addingTimeInterval(170))
        ]
        stub.recoverable = RecoverableSession(activity: .strength, startedAt: start, elapsed: 600, segments: sets)
        let store = stub.makeStore()
        store.strengthPreferences = Preferences()
        await store.recover()

        let status = try #require(status(store))
        #expect(status.sets == 2)
        #expect(status.restUntil == nil)
        #expect(status.readySince == start.addingTimeInterval(170), "no set is assumed under way")
    }

    @Test("Naming the set just done carries the exercise to the next, and keeps it recent")
    func chooseExercise() async throws {
        let (stub, store) = await strength()
        let preferences = Preferences()
        store.strengthPreferences = preferences
        store.chooseExercise(StrengthExerciseID(rawValue: "squat"))
        #expect(try #require(status(store)).exerciseName == nil, "nothing to name before a first set")

        stub.clock.advance(by: 45)
        await store.finishSet()
        store.chooseExercise(StrengthExerciseID(rawValue: "squat"))
        let named = try #require(status(store))
        #expect(named.exerciseName == StrengthCatalog.exercise(StrengthExerciseID(rawValue: "squat"))?.name)
        #expect(store.exerciseLibrary.recentIDs.first?.rawValue == "squat")

        store.startSet()
        stub.clock.advance(by: 45)
        await store.finishSet()
        #expect(store.strength?.sets.last?.exercise?.rawValue == "squat")
    }

    @Test("A new exercise is kept and named on the set")
    func createExercise() async throws {
        let (stub, store) = await strength()
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.createExercise(named: "Presse à mollets")
        #expect(try #require(status(store)).exerciseName == "Presse à mollets")
        #expect(store.exerciseLibrary.custom.map(\.name) == ["Presse à mollets"])
    }

    @Test("Reps and load entered during the rest go on the set just done, and on to the next")
    func enterSet() async throws {
        let (stub, store) = await strength()
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.takeRest()
        store.enterSet(reps: 10, loadKilograms: 40)
        let entered = try #require(status(store))
        #expect(entered.reps == 10)
        #expect(entered.loadKilograms == 40)
        #expect(entered.restUntil != nil, "the rest keeps counting")

        store.startSet()
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.enterSet(reps: 8, loadKilograms: nil)
        let sets = try #require(store.strength?.sets)
        #expect(sets.map(\.reps) == [10, 8])
        #expect(sets.map(\.loadKilograms) == [40, nil])
    }

    @Test("The sets go to the iPhone when the session ends, tied to its leg")
    func sendsDetail() async throws {
        let (stub, store) = await strength()
        let sent = Sent()
        store.sendDetail = { sent.details.append($0) }
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.createExercise(named: "Presse à mollets")
        await store.stop()

        let detail = try #require(sent.details.first)
        #expect(detail.legIndex == 0)
        #expect(detail.strength?.sets.count == 1)
        #expect(detail.intervals == nil)
        let id = try #require(detail.strength?.sets.first?.exercise)
        #expect(detail.exerciseName(id) == "Presse à mollets")
        #expect(stub.stampedDetails == [detail], "kept in Santé too, for a transfer that never arrives")
    }

    @Test("A session with nothing to tell sends nothing")
    func sendsNothing() async {
        let (_, store) = await strength(startingSet: false)
        let sent = Sent()
        store.sendDetail = { sent.details.append($0) }
        await store.stop()
        #expect(sent.details.isEmpty)
    }
}

/// Routines on the wrist (#884).
extension WatchStrengthTests {
    private var upperBody: Routine {
        Routine(name: "Haut", content: .strength([
            RoutineExercise(exercise: StrengthExerciseID(rawValue: "bench-press"), sets: 2, reps: 10, loadKilograms: 40, restSeconds: 60),
            RoutineExercise(exercise: StrengthExerciseID(rawValue: "squat"), sets: 1, reps: 8, loadKilograms: 60, restSeconds: 120)
        ]))
    }

    @Test("A routine guides each set with its target and its rest")
    func routine() async throws {
        let (stub, store) = await strength()
        store.startRoutine(upperBody)
        let first = try #require(status(store))
        #expect(first.routineName == "Haut")
        #expect(first.planned?.number == 1)
        #expect(first.plannedExerciseName == StrengthCatalog.exercise(StrengthExerciseID(rawValue: "bench-press"))?.name)

        stub.clock.advance(by: 40)
        await store.finishSet()
        let resting = try #require(status(store))
        #expect(resting.reps == 10)
        #expect(resting.loadKilograms == 40)
        #expect(resting.restUntil == stub.clock.now.addingTimeInterval(60))
        #expect(resting.planned?.number == 2)
    }

    @Test("Skipping an exercise and adding a set change the routine")
    func changeRoutine() async throws {
        let (_, store) = await strength()
        store.startRoutine(upperBody)
        store.addPlannedSet()
        #expect(try #require(status(store)).planned?.ofSets == 3)
        store.skipExercise()
        #expect(try #require(status(store)).planned?.exercise.rawValue == "squat")
    }

    @Test("A routine under way survives a relaunch, at the set it was at")
    func routineRelaunch() async throws {
        let preferences = Preferences()
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.strengthPreferences = preferences
        await store.start(activity: .strength)
        store.startRoutine(upperBody)
        store.startSet()
        let start = stub.clock.now
        stub.clock.advance(by: 40)
        await store.finishSet()

        let relaunched = WorkoutHealthKitStub()
        relaunched.recoverable = RecoverableSession(
            activity: .strength,
            startedAt: start,
            elapsed: 60,
            segments: [DateInterval(start: start, duration: 40)]
        )
        let recovered = relaunched.makeStore()
        recovered.strengthPreferences = preferences
        await recovered.recover()
        let status = try #require(status(recovered))
        #expect(status.sets == 1)
        #expect(status.planned?.number == 2)
    }
}

/// A free session from the first exercise to the summary (#997).
extension WatchStrengthTests {
    @Test("A free session: objective, set, « Fait », next objective, other exercise, summary")
    func freeSession() async throws {
        let (stub, store) = await strength(startingSet: false)
        let press = StrengthExerciseID(rawValue: "leg-press")
        let back = StrengthExerciseID(rawValue: "lat-pulldown")
        store.openStrength(with: StrengthSetDetails(exercise: press, reps: 10, loadKilograms: 90))
        let waiting = try #require(status(store))
        #expect(waiting.readySince != nil)
        #expect(waiting.reps == 10)

        store.startSet()
        stub.clock.advance(by: 40)
        await store.finishSet()
        store.enterSet(reps: 8, loadKilograms: 90)
        let done = try #require(status(store))
        #expect(done.doneReps == 8)
        #expect(done.reps == 8, "the next set aims at what was done, by default")

        store.takeRest()
        store.setTarget(reps: 10, loadKilograms: 95)
        let resting = try #require(status(store))
        #expect(resting.doneReps == 8)
        #expect(resting.reps == 10)
        #expect(resting.loadKilograms == 95)

        store.startSet()
        stub.clock.advance(by: 40)
        await store.finishSet()
        store.switchExercise(to: back)
        store.setTarget(reps: 12, loadKilograms: 35)
        store.startSet()
        stub.clock.advance(by: 40)
        await store.finishSet()

        let recap = try #require(status(store)).recap
        #expect(recap.map(\.name) == [press, back].map { StrengthCatalog.exercise($0)?.name })
        #expect(recap.count == 2)
        #expect(store.strength?.sets.map(\.loadKilograms) == [90, 95, 35])
    }
}

final class Sent {
    var details: [SessionDetail] = []
}

/// Gyms and their empty weights (#984).
extension WatchStrengthTests {
    @Test("The gym chosen gives the empty weight of the set's machine")
    func gymEmptyWeight() async throws {
        let (stub, store) = await strength()
        let legPress = StrengthExerciseID(rawValue: "leg-press")
        let gym = Gym(name: "Salle du centre", emptyWeights: [legPress: 50])
        GymBookPreference.write(GymBook(updatedAt: stub.clock.now, gyms: [gym]), to: store.strengthPreferences)
        // As the iPhone's sync does (#1036).
        store.forgetStrengthReferences()
        #expect(store.gyms == [gym])
        #expect(store.gym == nil)

        store.chooseGym(gym.id)
        stub.clock.advance(by: 45)
        await store.finishSet()
        store.chooseExercise(legPress)
        #expect(try #require(status(store)).emptyWeight == 50)

        store.chooseExercise(StrengthExerciseID(rawValue: "squat"))
        #expect(try #require(status(store)).emptyWeight == nil)
    }
}

/// A set under way when the session stops (#1004).
extension WatchStrengthTests {
    @Test("« Arrêter » during a set keeps it: segment, detail and summary (#1004)")
    func stopDuringASet() async throws {
        let (stub, store) = await strength()
        let sent = Sent()
        store.sendDetail = { sent.details.append($0) }
        let start = stub.clock.now
        stub.clock.advance(by: 45)
        await store.stop()

        #expect(stub.segments == [DateInterval(start: start, end: stub.clock.now)])
        #expect(try #require(sent.details.first).strength?.sets.count == 1)
        guard case .ended(let metrics, _) = store.state else {
            Issue.record("expected an ended session, got \(store.state)")
            return
        }
        #expect(metrics.strength?.sets == 1)
    }
}
