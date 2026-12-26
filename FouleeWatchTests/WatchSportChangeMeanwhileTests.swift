import FouleeDomain
import Foundation
import HealthKit
import Testing
@testable import FouleeWatch

/// A pause or a change back that lands while a change of sport is being
/// written is kept (#1576): the change used to overwrite both.
@Suite("Watch sport change, meanwhile")
struct WatchSportChangeMeanwhileTests {
    private let base = ManualClock.origin

    private func estimate(_ activity: SessionActivity, at offset: TimeInterval) -> MotionActivityEstimate {
        motionEstimate(
            startDate: base.addingTimeInterval(offset),
            walking: activity == .walking,
            running: activity == .running
        )
    }

    /// Starts the change and returns once the closing leg's save is waiting.
    private func changeHeld(
        _ store: WatchWorkoutStore,
        stub: WorkoutHealthKitStub
    ) async -> (change: Task<Void, Never>, release: () -> Void) {
        let (held, hold) = AsyncStream<Void>.makeStream()
        let (gate, release) = AsyncStream<Void>.makeStream()
        stub.finishHold = { [stub] in
            stub.finishHold = nil
            hold.yield()
            for await _ in gate { break }
        }
        let change = Task { await store.splitIfDue(at: WorkoutHealthKitStub.runDue) }
        for await _ in held { break }
        return (change, { release.yield() })
    }

    @Test("A change back detected during the change is recorded after it")
    func aChangeBackIsKept() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await stub.walkTurningIntoARun()
        let (change, release) = await changeHeld(store, stub: stub)

        store.detection.ingest(estimate(.walking, at: 110))
        release()
        await change.value

        let activity = try #require(store.state.activeMetrics).activity
        #expect(activity == .walking)
        #expect(store.leg.activity == .running)
        #expect(store.gait.pending?.activity == .walking)
        await store.splitIfDue(at: base.addingTimeInterval(600))
        #expect(stub.startedLegs.count == 3)
        #expect(stub.startedLegs.last?.configuration.activityType == .walking)
    }

    @Test("A change back that comes due during the change waits for its end")
    func aChangeBackDueMeanwhileWaits() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await stub.walkTurningIntoARun()
        let (change, release) = await changeHeld(store, stub: stub)

        store.detection.ingest(estimate(.walking, at: 110))
        // A batch comes while the walk's save is still waiting, the change
        // back long due by then.
        await store.splitIfDue(at: base.addingTimeInterval(600))
        #expect(stub.finishCalls == 0, "the leg being closed is not closed a second time")
        #expect(stub.startedLegs.count == 1, "no leg opens beside the change under way")
        #expect(store.gait.pending?.activity == .walking)

        release()
        await change.value
        #expect(stub.finishCalls == 1)
        #expect(stub.startedLegs.map(\.configuration.activityType) == [.walking, .running])

        await store.splitIfDue(at: base.addingTimeInterval(600))
        #expect(stub.finishCalls == 2)
        #expect(stub.startedLegs.map(\.configuration.activityType) == [.walking, .running, .walking])
        #expect(store.finishedLegs.map(\.activity) == [.walking, .running])
    }

    @Test("A change back and forth during the change leaves nothing to record")
    func backAndForthIsMoot() async {
        let stub = WorkoutHealthKitStub()
        let store = await stub.walkTurningIntoARun()
        let (change, release) = await changeHeld(store, stub: stub)

        store.detection.ingest(estimate(.walking, at: 110))
        store.detection.ingest(estimate(.running, at: 115))
        release()
        await change.value

        #expect(store.gait.pending == nil)
        #expect(store.leg.activity == .running)
    }

    @Test("A pause during the change pauses the leg it opens")
    func aPauseIsCarried() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await stub.walkTurningIntoARun()
        let (change, release) = await changeHeld(store, stub: stub)

        store.pause()
        stub.clock.advance(by: 30)
        release()
        await change.value

        let metrics = try #require(store.state.activeMetrics)
        #expect(metrics.isPaused)
        // The sport the paused leg records, the one Santé receives (#1553).
        #expect(metrics.activity == .running)
        // The closing walk's session, then the run's.
        #expect(stub.pauseCalls == 2)
        let walk = try #require(metrics.legs.first)
        #expect(walk.pausedSince == nil)
        #expect(walk.elapsed(at: stub.clock.now) == 60)
        // The run began at 60 s and stood still from the pause at 120 s.
        #expect(metrics.elapsed == 120)

        stub.clock.advance(by: 30)
        store.resume()
        #expect(stub.resumeCalls == 1)
        #expect(store.leg.clock.pausedDuration == 60)
        #expect(store.isPaused == false)
    }

    @Test("A pause ended during the change leaves the next leg running, the stretch left out")
    func aPauseEndedMeanwhile() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await stub.walkTurningIntoARun()
        let (change, release) = await changeHeld(store, stub: stub)

        store.pause()
        stub.clock.advance(by: 30)
        store.resume()
        release()
        await change.value

        #expect(store.isPaused == false)
        #expect(store.leg.clock.pausedDuration == 30)
        // Detection starts over from the run, and the screen names it.
        let activity = try #require(store.state.activeMetrics).activity
        #expect(activity == .running)
        let walk = try #require(store.finishedLegs.first)
        #expect(walk.pausedDuration == 0)
    }
}
