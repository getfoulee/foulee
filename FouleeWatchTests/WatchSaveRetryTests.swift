import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// « Réessayer » after a failed save (#1324): one try at a time, and the
/// summary knows a try is running.
@Suite("Watch save retry")
struct WatchSaveRetryTests {
    @Test("A retry says it is running until Santé answers, and only then")
    func retryFlagsItself() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        stub.finishError = StubError()
        await store.stop()
        #expect(store.isRetrying == false)
        stub.finishError = nil
        var retryingWhileFinishing: Bool?
        stub.onFinish = { retryingWhileFinishing = store.isRetrying }

        await store.retrySave()

        #expect(try #require(retryingWhileFinishing))
        #expect(store.isRetrying == false)
        #expect(store.state.ended?.saveFailed == false)
    }

    @Test("A second tap on « Réessayer » while a retry runs does nothing")
    func secondRetryIsIgnored() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        stub.finishError = StubError()
        await store.stop()
        stub.finishError = nil
        // Like the real one, finishing gives the main actor back: the second
        // tap lands in between.
        stub.finishHold = { await Task.yield() }

        async let first: Void = store.retrySave()
        async let second: Void = store.retrySave()
        _ = await (first, second)

        // One for « Arrêter », one for the retry.
        #expect(stub.finishCalls == 2)
        #expect(store.state.ended?.saveFailed == false)
    }

    @Test("A retry that fails again can be tried once more")
    func failedRetryFreesTheButton() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        stub.finishError = StubError()
        await store.stop()
        await store.retrySave()
        #expect(store.isRetrying == false)
        stub.finishError = nil

        await store.retrySave()

        #expect(stub.finishCalls == 3)
        #expect(store.state.ended?.saveFailed == false)
    }
}
