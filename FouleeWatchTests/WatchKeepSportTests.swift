import FouleeDomain
import Foundation
import HealthKit
import Testing
@testable import FouleeWatch

/// « Garder » and « Détection auto » in Contrôles (#1329): a slow jogger the
/// detection reads as a walker keeps the run, and no automatic change happens
/// until the end of the outing or until the detection is handed back.
@Suite("Keep the detected sport")
struct WatchKeepSportTests {
    private let base = ManualClock.origin

    private func estimate(_ activity: SessionActivity, at offset: TimeInterval) -> MotionActivityEstimate {
        motionEstimate(
            startDate: base.addingTimeInterval(offset),
            walking: activity == .walking,
            running: activity == .running
        )
    }

    private func startedSession(as activity: SessionActivity, stub: WorkoutHealthKitStub) async -> WatchWorkoutStore {
        let store = stub.makeStore(detection: WatchActivityDetection(source: .inert, pedometer: .inert))
        await store.start(activity: activity)
        return store
    }

    private func metrics(of store: WatchWorkoutStore) -> WatchWorkoutMetrics? {
        guard case .active(let metrics) = store.state else { return nil }
        return metrics
    }

    @Test("A walk or a run offers to keep the sport it records")
    func offered() async {
        let stub = WorkoutHealthKitStub()
        let store = await startedSession(as: .running, stub: stub)

        #expect(store.gaitDetection == .automatic(recording: .running))
    }

    @Test("A sport that never switches by itself has nothing to keep")
    func notForAHike() async {
        let stub = WorkoutHealthKitStub()
        let store = await startedSession(as: .hiking, stub: stub)

        store.keepSport()

        #expect(store.gaitDetection == nil)
        #expect(!store.keepsSport)
    }

    @Test("Keeping the sport cancels a change waiting to be recorded")
    func cancelsThePendingChange() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await startedSession(as: .running, stub: stub)
        store.detection.ingest(estimate(.walking, at: 60))
        let activity = try #require(metrics(of: store)).activity
        #expect(activity == .walking)

        store.keepSport()

        let kept = try #require(metrics(of: store))
        #expect(kept.activity == .running)
        #expect(kept.gaitDetection == .kept(.running))
        await store.splitIfDue(at: base.addingTimeInterval(60 + WatchWorkoutStore.minimumRunDuration))
        #expect(stub.startedLegs.count == 1)
        #expect(stub.endCollectionCalls == 0)
    }

    @Test("Once kept, no detected change renames the screen or cuts the outing")
    func noAutomaticChange() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await startedSession(as: .running, stub: stub)
        store.keepSport()

        store.detection.ingest(estimate(.walking, at: 60))
        store.detection.ingest(estimate(.walking, at: 120))

        let activity = try #require(metrics(of: store)).activity
        #expect(activity == .running)
        #expect(store.pendingSplit == nil)
        await store.splitIfDue(at: base.addingTimeInterval(600))
        #expect(stub.startedLegs.count == 1)
    }

    @Test("« Détection auto » lets the watch switch again, from now")
    func detectAgain() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await startedSession(as: .walking, stub: stub)
        store.keepSport()
        store.detection.ingest(estimate(.running, at: 30))

        store.detectSportAgain()
        let gaitDetection = try #require(metrics(of: store)).gaitDetection
        #expect(gaitDetection == .automatic(recording: .walking))
        store.detection.ingest(estimate(.running, at: 60))

        let activity = try #require(metrics(of: store)).activity
        #expect(activity == .running)
        await store.splitIfDue(at: base.addingTimeInterval(60 + WatchWorkoutStore.minimumRunDuration))
        #expect(stub.startedLegs.count == 2)
        #expect(stub.startedLegs.last?.configuration.activityType == .running)
    }

    @Test("A new outing starts with the detection on")
    func newOutingDetectsAgain() async {
        let stub = WorkoutHealthKitStub()
        let store = await startedSession(as: .walking, stub: stub)
        store.keepSport()
        await store.stop()
        store.reset()

        await store.start(activity: .walking)

        #expect(store.gaitDetection == .automatic(recording: .walking))
    }
}
