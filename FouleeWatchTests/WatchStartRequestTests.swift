import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// The one way the watch starts a session (#1073).
@MainActor
@Suite("Watch start request")
struct WatchStartRequestTests {
    private static func activeMetrics(of store: WatchWorkoutStore) -> WatchWorkoutMetrics? {
        if case .active(let metrics) = store.state { metrics } else { nil }
    }

    @Test("A start is remembered once, with the store's clock")
    func recordsTheStart() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        var recorded: [(SessionActivity, Date)] = []
        store.recordsStart = { recorded.append(($0, $1)) }

        await store.start(.plain(.running))

        #expect(recorded.map(\.0) == [.running])
        #expect(recorded.map(\.1) == [stub.clock.now])
        #expect(stub.startCalls == 1)
    }

    @Test("A second tap while Santé is still asked starts nothing more")
    func aDoubleTapStartsOneSession() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }

        async let first: Void = store.start(.plain(.walking))
        async let second: Void = store.start(.plain(.walking))
        _ = await (first, second)

        #expect(stub.startCalls == 1)
    }

    @Test("A swim starts in the pool chosen")
    func aSwimStartsInItsPool() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }

        await store.start(.swim(.poolSwimming, .standard))

        let metrics = try #require(Self.activeMetrics(of: store))
        #expect(metrics.pool == .standard)
    }

    @Test("The store says it is starting while Santé is asked, and not after (#1322)")
    func saysItIsStarting() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }
        var startingWhileAsked: Bool?
        stub.authHold = { startingWhileAsked = store.isStarting }

        await store.start(.plain(.walking))

        #expect(startingWhileAsked == true)
        #expect(store.isStarting == false)
    }

    @Test("A failed start stops saying it is starting (#1322)")
    func aFailedStartEnds() async {
        let stub = WorkoutHealthKitStub()
        stub.authError = StubError()
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }

        await store.start(.plain(.walking))

        #expect(store.state == .idle)
        #expect(store.isStarting == false)
        #expect(store.lastError?.detail == "boom")
    }

    @Test("A past failure is gone as soon as the next start begins (#1322)")
    func aNewStartClearsThePastError() async throws {
        let stub = WorkoutHealthKitStub()
        stub.authError = StubError()
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }
        await store.start(.plain(.walking))
        try #require(store.lastError?.detail == "boom")
        stub.authError = nil
        var errorWhileAsked: FailureNotice?? = .none
        stub.authHold = { errorWhileAsked = .some(store.lastError) }

        await store.start(.plain(.walking))

        #expect(errorWhileAsked == .some(nil))
        #expect(store.lastError == nil)
        #expect(Self.activeMetrics(of: store) != nil)
    }

    /// A strength session done and put away, then a store whose next start fails.
    private func afterAStrengthSession() async -> (WorkoutHealthKitStub, WatchWorkoutStore) {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }
        store.outingSaved = {}
        store.strength.preferences = WatchStrengthTests.Preferences()
        await store.start(.strength(.strength, opening: nil))
        store.startSet()
        stub.clock.advance(by: 40)
        await store.finishSet()
        await store.stop()
        store.reset()
        stub.startError = StubError()
        return (stub, store)
    }

    @Test("A first set chosen for a start that failed leaves the last session's sets alone")
    func aFailedStartOpensNoSet() async throws {
        let (_, store) = await afterAStrengthSession()
        let before = try #require(store.strength.tracker)

        await store.start(.strength(.strength, opening: StrengthSetDetails(
            exercise: StrengthExerciseID(rawValue: "leg-press"), reps: 10, loadKilograms: 90
        )))

        #expect(store.state == .idle)
        #expect(store.strength.tracker == before)
    }

    @Test("A routine chosen for a start that failed leaves the last session's sets alone")
    func aFailedStartFollowsNoRoutine() async throws {
        let (_, store) = await afterAStrengthSession()
        let before = try #require(store.strength.tracker)

        await store.start(.routine(Routine(name: "Haut", content: .strength([
            RoutineExercise(
                exercise: StrengthExerciseID(rawValue: "bench-press"), sets: 2, reps: 10, loadKilograms: 40, restSeconds: 60
            )
        ]))))

        #expect(store.state == .idle)
        #expect(store.strength.tracker == before)
        #expect(store.strength.savedRoutinePlan() == nil)
    }

    @Test("A plan still comes with a start that worked")
    func aGoodStartKeepsWhatComesWithIt() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }
        store.strength.preferences = WatchStrengthTests.Preferences()

        await store.start(.intervals(.hiit, IntervalPlan(work: .time(40), recovery: .time(20), repeats: 3)))

        #expect(try #require(Self.activeMetrics(of: store)).intervals?.step?.kind == .work)
    }
}
