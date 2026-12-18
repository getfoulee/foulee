import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// A save the system never answers no longer holds « Enregistrement… » over
/// every control (issue #972).
@Suite("Watch save deadline")
struct WatchSaveDeadlineTests {
    @Test("A save that never answers ends on the failed summary, retryable (#972)")
    func hungSaveExpires() async {
        let stub = WorkoutHealthKitStub()
        stub.finishHold = never
        stub.deadline = { _ in }
        let store = stub.makeStore()
        await store.start(activity: .walking)
        await store.stop()
        #expect(store.isSaving == false)
        #expect(ended(store) == true)
        #expect(store.lastError?.detail == Deadline.Expired().localizedDescription)
        #expect(store.lastError?.cause == .timedOut)
        #expect(store.lastError?.step == .save)
        #expect(stub.handleToken != nil)
    }

    @Test("A phone that never takes the last snapshot does not hold the save (#972)")
    func hungSendDoesNotHoldTheSave() async {
        let stub = WorkoutHealthKitStub()
        stub.deadline = { limit in
            guard limit == WatchWorkoutStore.sideDeadline else { return await never() }
        }
        let store = stub.makeStore()
        await store.start(activity: .walking)
        stub.sendHold = never
        await store.stop()
        #expect(store.isSaving == false)
        #expect(ended(store) == false)
        #expect(stub.finishCalls == 1)
    }

    @Test("A metadata write that never answers does not hold the save, runs included (#1006)", .timeLimit(.minutes(1)))
    func hungMetadataDoesNotHoldTheSave() async {
        let stub = WorkoutHealthKitStub()
        stub.deadline = { limit in
            guard limit == WatchWorkoutStore.sideDeadline else { return await never() }
        }
        let store = stub.makeStore()
        await store.start(activity: .downhillSkiing)
        store.climb.record(Elevation(ascent: 0, descent: 300), at: stub.clock.now)
        store.climb.record(Elevation(ascent: 280, descent: 300), at: stub.clock.now)
        store.climb.record(Elevation(ascent: 280, descent: 560), at: stub.clock.now)
        stub.metadataHold = never
        await store.stop()
        #expect(store.isSaving == false)
        #expect(ended(store) == false)
        #expect(stub.finishCalls == 1)
    }

    private func ended(_ store: WatchWorkoutStore) -> Bool? {
        guard case .ended(_, let saveFailed) = store.state else { return nil }
        return saveFailed
    }
}

extension WorkoutHealthKitStub {
    /// Whether the store let go of the handle. `Deadline.run` resumes its
    /// caller from inside the task running the call, and that task holds the
    /// call's closure, and so the handle, until it returns a moment later:
    /// `stop()` returning is not yet the release, so give it a few turns.
    func handleReleased() async -> Bool {
        for _ in 0..<1_000 where handleToken != nil {
            await Task.yield()
        }
        return handleToken == nil
    }
}
