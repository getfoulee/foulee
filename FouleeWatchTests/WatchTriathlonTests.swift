import CoreLocation
import FouleeDomain
import FouleeHealth
import Foundation
import HealthKit
import Testing
@testable import FouleeWatch

/// A triathlon on the wrist (#754): one session, its stages begun inside it.
@Suite("Watch triathlon")
struct WatchTriathlonTests {
    private func triathlon(locks: Locks = Locks()) async -> (WorkoutHealthKitStub, WatchWorkoutStore) {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.lockWater = { locks.count += 1 }
        store.pausesRidesAtStops = { true }
        await store.start(activity: .triathlon)
        return (stub, store)
    }

    private func shown(_ store: WatchWorkoutStore) -> WatchWorkoutMetrics? {
        guard case .active(let metrics) = store.state else { return nil }
        return metrics
    }

    @Test("A triathlon opens one swimBikeRun session and begins the swim, water lock on")
    func startsWithTheSwim() async throws {
        let locks = Locks()
        let (stub, store) = await triathlon(locks: locks)
        #expect(stub.startCalls == 1)
        #expect(stub.startedConfiguration?.activityType == .swimBikeRun)
        #expect(stub.begunActivities.map(\.type) == [.swimming])
        let metrics = try #require(shown(store))
        #expect(metrics.triathlon?.stage == .swim)
        #expect(metrics.activity == .openWaterSwimming)
        #expect(locks.count == 1)
    }

    @Test("« Suivant » walks through both transitions to the run, in the same session")
    func everyStage() async throws {
        let (stub, store) = await triathlon()
        for _ in 0..<4 {
            stub.clock.advance(by: 60)
            store.advanceTriathlon()
        }
        #expect(stub.begunActivities.map(\.type) == [.swimming, .transition, .cycling, .transition, .running])
        #expect(stub.begunActivities.last?.date == stub.clock.now)
        #expect(stub.startCalls == 1, "never a second workout")
        let metrics = try #require(shown(store))
        #expect(metrics.triathlon?.stage == .run)
        #expect(metrics.activity == .running)

        store.advanceTriathlon()
        #expect(stub.begunActivities.count == 5, "nothing after the run")
    }

    @Test("A transition keeps the discipline it follows on screen, and is timed from its start")
    func transition() async throws {
        let (stub, store) = await triathlon()
        stub.clock.advance(by: 1_800)
        store.advanceTriathlon()
        let metrics = try #require(shown(store))
        #expect(metrics.triathlon == TriathlonProgress(stage: .firstTransition, since: stub.clock.now))
        #expect(metrics.activity == .openWaterSwimming)
    }

    @Test("Only the ride pauses at its stops")
    func autoPauseOnTheBikeOnly() async {
        let (stub, store) = await triathlon()
        stub.clock.advance(by: 60)
        store.checkAutoPause(at: stub.clock.now)
        #expect(!store.isPaused, "the swim never pauses itself")

        store.advanceTriathlon()
        store.advanceTriathlon()
        stub.clock.advance(by: AutoPauseRule.stopDelay)
        store.checkAutoPause(at: stub.clock.now)
        #expect(store.isPaused, "the ride does")

        store.advanceTriathlon()
        #expect(!store.isPaused, "« Suivant » resumes")
        stub.clock.advance(by: 60)
        store.checkAutoPause(at: stub.clock.now)
        #expect(!store.isPaused, "the transition does not")
    }

    @Test("A pause and its resume keep the stage's discipline on screen")
    func pauseKeepsTheDiscipline() async throws {
        let (stub, store) = await triathlon()
        store.advanceTriathlon()
        store.advanceTriathlon()
        stub.clock.advance(by: AutoPauseRule.stopDelay)
        store.checkAutoPause(at: stub.clock.now)
        try #require(store.isPaused)
        #expect(try #require(shown(store)).activity == .cycling, "paused at a red light")

        store.resume()
        try #require(!store.isPaused)
        #expect(try #require(shown(store)).activity == .cycling, "resumed")

        store.advanceTriathlon()
        store.pause()
        try #require(store.isPaused)
        #expect(try #require(shown(store)).activity == .cycling, "a transition keeps the discipline it follows")
        store.resume()
        #expect(try #require(shown(store)).activity == .cycling)
    }

    @Test("A triathlon picked up after a relaunch finds its stage without beginning it again")
    func recovery() async throws {
        let stub = WorkoutHealthKitStub()
        stub.recoverable = RecoverableSession(
            activity: .triathlon, startedAt: stub.clock.now, elapsed: 0, activitiesBegun: 3
        )
        let store = stub.makeStore()
        await store.recover()
        let metrics = try #require(shown(store))
        #expect(metrics.triathlon?.stage == .bike)
        #expect(metrics.activity == .cycling)
        #expect(stub.begunActivities.isEmpty)
    }
}

@MainActor
private final class Locks {
    var count = 0
}
