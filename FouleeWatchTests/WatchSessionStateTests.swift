import FouleeDomain
import FouleeHealth
import Foundation
import HealthKit
import os
import Testing
@testable import FouleeWatch

/// The store follows what HealthKit does to the session on its own (#1010).
@Suite("Watch session state from HealthKit")
struct WatchSessionStateTests {
    @Test("A pause and a resume from the watch reach the outing")
    func pauseAndResumeFollowed() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        store.follow(.paused)
        #expect(store.isPaused)
        store.follow(.running)
        #expect(!store.isPaused)
    }

    @Test("The store's own pause coming back changes nothing")
    func ownPauseEchoIgnored() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        store.pause()
        store.follow(.paused)
        #expect(store.isPaused)
        #expect(stub.pauseCalls == 1)
    }

    @Test("An end nothing asked for ends the outing on the retryable summary")
    func unexpectedEndFails() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        store.follow(.ended)
        let saveFailed = try #require(ended(store))
        #expect(saveFailed)
        #expect(store.lastError != nil)
    }

    @Test("The end of a closed leg's session leaves the outing running")
    func closedLegEndIgnored() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        store.follow(.ended, from: ObjectIdentifier(NSObject()))
        #expect(ended(store) == nil)
    }

    @Test("The end of a saved outing's session leaves the summary alone")
    func endAfterStopIgnored() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        await store.stop()
        store.follow(.ended)
        #expect(ended(store) == false)
        #expect(store.lastError == nil)
    }

    @Test("The altimeter stops when the session fails, and on reset")
    func altimeterStops() async {
        let feed = AltitudeFeed()
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore(climb: WatchClimbStore(source: feed.client))
        await store.start(activity: .walking)
        await feed.waitUntil(listening: 1)
        store.handleSessionFailure("boom")
        #expect(await feed.waitUntil(stopped: 1))

        store.reset()
        await store.start(activity: .walking)
        await feed.waitUntil(listening: 2)
        store.reset()
        #expect(await feed.waitUntil(stopped: 2))
    }

    private func ended(_ store: WatchWorkoutStore) -> Bool? {
        guard case .ended(_, let saveFailed) = store.state else { return nil }
        return saveFailed
    }
}

/// An altimeter that never reads, and counts who listens and who stopped.
private final class AltitudeFeed: Sendable {
    private let counts = OSAllocatedUnfairLock(initialState: (listening: 0, stopped: 0))

    var client: AltitudeClient {
        AltitudeClient { [counts] in
            AsyncStream { continuation in
                counts.withLock { $0.listening += 1 }
                continuation.onTermination = { _ in counts.withLock { $0.stopped += 1 } }
            }
        }
    }

    @discardableResult
    func waitUntil(listening: Int) async -> Bool {
        await waitFor { $0.listening >= listening }
    }

    func waitUntil(stopped: Int) async -> Bool {
        await waitFor { $0.stopped >= stopped }
    }

    private func waitFor(_ done: @escaping @Sendable ((listening: Int, stopped: Int)) -> Bool) async -> Bool {
        // Qualified: the methods above would otherwise shadow the shared wait.
        await FouleeWatchTests.waitUntil { counts.withLock { done($0) } }
    }
}
