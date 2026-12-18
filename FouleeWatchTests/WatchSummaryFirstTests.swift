import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// The summary at once, the save behind it (#1325): « Arrêter » used to wait
/// on the phone, the climb and Santé, up to a minute under « Enregistrement… ».
@Suite("Watch summary before the save")
struct WatchSummaryFirstTests {
    @Test("The summary is up, with its figures, before Santé is asked")
    func summaryBeforeSave() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        stub.clock.advance(by: 600)
        var seenWhileSaving: (metrics: WatchWorkoutMetrics, saveFailed: Bool)?
        var savingFlag: Bool?
        stub.finishHold = {
            seenWhileSaving = store.state.ended
            savingFlag = store.isSaving
        }

        await store.stop()

        let seen = try #require(seenWhileSaving)
        #expect(seen.saveFailed == false)
        #expect(seen.metrics.elapsed == 600)
        #expect(seen.metrics.legs.count == 1)
        #expect(savingFlag == true)
        #expect(store.isSaving == false)
        #expect(store.state.ended?.saveFailed == false)
    }

    @Test("The summary does not wait on the phone's last snapshot")
    func summaryBeforeSnapshot() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        var endedWhileSending: Bool?
        stub.sendHold = { endedWhileSending = store.state.ended != nil }

        await store.stop()

        #expect(try #require(endedWhileSending))
        #expect(stub.sentSnapshots.last?.isEnded == true)
        #expect(stub.sentAfterEnd.last == false)
    }

    @Test("The last snapshot goes beside the climb's stamp, not ahead of it", .timeLimit(.minutes(1)))
    func snapshotBesideTheStamps() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        store.climb.record(.zero, at: stub.clock.now)
        stub.clock.advance(by: 600)
        store.climb.record(Elevation(ascent: 40, descent: 10), at: stub.clock.now)
        let stamping = Flag()
        // Sent ahead of the stamps, this send would wait for good.
        stub.sendHold = {
            while !stamping.isOn { await Task.yield() }
        }
        stub.metadataHold = { stamping.isOn = true }

        await store.stop()

        #expect(stub.climbs.count == 1)
        #expect(stub.sentSnapshots.last?.isEnded == true)
        #expect(stub.finishCalls == 1)
    }

    @Test("A save held to its deadline keeps the summary up, then offers « Réessayer »", .timeLimit(.minutes(1)))
    func heldSaveThenRetry() async throws {
        let stub = WorkoutHealthKitStub()
        let (expiry, expire) = AsyncStream<Void>.makeStream()
        stub.deadline = { limit in
            guard limit == WatchWorkoutStore.saveDeadline else { return await never() }
            for await _ in expiry { return }
        }
        stub.finishHold = never
        let store = stub.makeStore()
        await store.start(activity: .walking)

        let stopping = Task { await store.stop() }
        while store.state.ended == nil { await Task.yield() }

        #expect(store.state.ended?.saveFailed == false)
        #expect(store.isSaving)
        expire.yield()
        expire.finish()
        await stopping.value
        #expect(store.isSaving == false)
        #expect(store.state.ended?.saveFailed == true)
        #expect(store.lastError?.detail == Deadline.Expired().localizedDescription)
    }

    @Test("Days in a row show once saved, and only when the iPhone sent them")
    func streakLine() {
        let saving = WatchFinishedView(metrics: .zero, saveFailed: false, isSaving: true, streak: 13, onRetry: {}, onDone: {})
        #expect(saving.streakText == nil)
        let saved = WatchFinishedView(metrics: .zero, saveFailed: false, streak: 13, onRetry: {}, onDone: {})
        #expect(saved.streakText?.contains("13") == true)
        let unknown = WatchFinishedView(metrics: .zero, saveFailed: false, onRetry: {}, onDone: {})
        #expect(unknown.streakText == nil)
        let failed = WatchFinishedView(metrics: .zero, saveFailed: true, streak: 13, onRetry: {}, onDone: {})
        #expect(failed.streakText == nil)
    }
}

/// A switch two stub closures share, on the main actor like the store.
private final class Flag {
    var isOn = false
}
