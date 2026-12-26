import FouleeDomain
import FouleeHealth
import Foundation
import HealthKit
import Testing
@testable import FouleeWatch

/// A change of sport that Santé never answers, or refuses, holds nothing
/// behind it and loses nothing (#1576): « Arrêter », « Annuler » and the
/// low-battery stop go through, and the leg that was not saved is saved at
/// the end.
@Suite("Watch bounded sport change")
struct WatchBoundedSportChangeTests {
    private let base = ManualClock.origin
    private let due = WorkoutHealthKitStub.runDue

    /// The next save never answers; the ones after it do.
    private func hangOnce(_ stub: WorkoutHealthKitStub) {
        stub.finishHold = { [stub] in
            stub.finishHold = nil
            await never()
        }
    }

    // MARK: - Nothing waits behind a change that never ends

    @Test("« Arrêter » goes through when the closing leg's save never answers")
    func stopAfterAHungClose() async throws {
        let stub = WorkoutHealthKitStub()
        stub.expireFirstSaveWaits(1)
        let store = await stub.walkTurningIntoARun()
        hangOnce(stub)

        let change = Task { [due] in await store.splitIfDue(at: due) }
        await waitUntil { store.legChange != nil }
        await store.stop()
        await change.value

        let ended = try #require(store.state.ended)
        #expect(store.isSaving == false)
        // The run opened all the same, and both legs reached Santé at the end.
        #expect(stub.startedLegs.count == 2)
        #expect(ended.metrics.legs.map(\.activity) == [.walking, .running])
        #expect(ended.saveFailed == false)
        // Each on its own builder: the run's, then the walk's.
        #expect(stub.finishedHandles == stub.handleIDs.reversed())
        #expect(store.unsavedLegs.isEmpty)
        #expect(store.sessionHandle == nil)
    }

    @Test("A leg whose collection was refused at the change ends it at the boundary before its save, whatever the run's did")
    func refusedCollectionEndsAtTheBoundary() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await stub.walkTurningIntoARun()
        stub.endCollectionError = StubError()
        await store.splitIfDue(at: due)
        try #require(store.unsavedLegs.count == 1)
        stub.endCollectionError = nil
        let boundary = store.leg.startedAt

        await store.stop()

        let (walk, run) = (try #require(stub.handleIDs.first), try #require(stub.handleIDs.last))
        #expect(stub.collectionEnds == [walk: boundary, run: stub.clock.now])
        #expect(stub.finishedHandles == [run, walk])
        #expect(store.state.ended?.saveFailed == false)
    }

    @Test("« Arrêter » goes through when the next leg never opens")
    func stopAfterAHungOpen() async throws {
        let stub = WorkoutHealthKitStub()
        stub.expireFirstSaveWaits(2)
        let store = await stub.walkTurningIntoARun()
        hangOnce(stub)
        stub.startHold = never

        let change = Task { [due] in await store.splitIfDue(at: due) }
        await waitUntil { store.legChange != nil }
        await store.stop()
        await change.value

        let ended = try #require(store.state.ended)
        #expect(store.isSaving == false)
        // The walk, whose save ran out of time too, is saved at the end.
        #expect(ended.saveFailed == false)
        #expect(stub.finishCalls == 1)
        #expect(store.unsavedLegs.isEmpty)
        #expect(store.lastError?.step == .record)
        #expect(store.lastError?.cause == .timedOut)
    }

    @Test("The low-battery stop goes through when the closing leg's save never answers")
    func lowBatteryAfterAHungClose() async throws {
        let stub = WorkoutHealthKitStub()
        stub.expireFirstSaveWaits(1)
        let store = await stub.walkTurningIntoARun()
        hangOnce(stub)
        stub.battery = BatteryReading(level: 0.04, isCharging: false)

        let change = Task { [due] in await store.splitIfDue(at: due) }
        await waitUntil { store.legChange != nil }
        await store.checkBattery()
        await change.value

        let ended = try #require(store.state.ended)
        #expect(store.endedOnLowBattery)
        #expect(ended.saveFailed == false)
        #expect(store.isSaving == false)
    }

    @Test("« Annuler » returns when the closing leg's save never answers")
    func discardAfterAHungClose() async throws {
        let stub = WorkoutHealthKitStub()
        stub.expireFirstSaveWaits(1)
        let store = await stub.walkTurningIntoARun()
        hangOnce(stub)

        let change = Task { [due] in await store.splitIfDue(at: due) }
        await waitUntil { store.legChange != nil }
        await store.discard()
        await change.value

        // The walk is a leg of its own by then: the outing can no longer be
        // dropped whole, and the controls are back.
        #expect(store.isDiscarding == false)
        #expect(stub.discardCalls == 0)
        _ = try #require(store.state.activeMetrics)
        #expect(store.allLegs(at: stub.clock.now).count == 2)
    }

    @Test("A next leg that opens after its deadline is taken, and the outing is measured again")
    func lateSessionIsTaken() async throws {
        let stub = WorkoutHealthKitStub()
        stub.expireFirstSaveWaits(2)
        let store = await stub.walkTurningIntoARun()
        let (gate, release) = AsyncStream<Void>.makeStream()
        hangOnce(stub)
        stub.startHold = { for await _ in gate { break } }

        await store.splitIfDue(at: due)
        #expect(store.sessionHandle == nil)
        #expect(store.lastError?.step == .record)
        // Paused meanwhile: the session that opens late is paused too.
        store.pause()
        release.yield()

        await waitUntil { store.sessionHandle != nil }
        #expect(store.sessionHandle?.sessionID == stub.handleIDs.last)
        #expect(stub.discardCalls == 0)
        // The walk's session alone was ended.
        #expect(stub.endCalls == 1)
        #expect(stub.pauseCalls == 1)
        #expect(store.lastError == nil)
        // Opened at the boundary, as the leg in flight: nothing is lost.
        #expect(stub.startedLegs.last?.at == store.leg.startedAt)

        // « Arrêter » saves the run through it, and the walk left unsaved.
        await waitUntil { stub.mirrorOffers == 2 }
        await store.stop()
        let ended = try #require(store.state.ended)
        #expect(ended.saveFailed == false)
        #expect(stub.finishCalls == 2)
    }

    @Test("A next leg that opens after its deadline and after the outing's end is dropped, not left running")
    func lateSessionAfterTheEndIsDropped() async throws {
        let stub = WorkoutHealthKitStub()
        stub.expireFirstSaveWaits(2)
        let store = await stub.walkTurningIntoARun()
        let (gate, release) = AsyncStream<Void>.makeStream()
        hangOnce(stub)
        stub.startHold = { for await _ in gate { break } }

        await store.splitIfDue(at: due)
        await store.stop()
        _ = try #require(store.state.ended)
        release.yield()

        await waitUntil { stub.discardCalls == 1 }
        // The walk's session, then the late one.
        #expect(stub.endCalls == 2)
        #expect(store.sessionHandle == nil)
    }

    // MARK: - A leg that would not save

    /// `finish` ends the session before it saves: a leg that fails to save is
    /// over all the same. Kept as the leg in flight, its clock ran on frozen
    /// figures and nothing after it was measured.
    @Test("A leg that cannot be saved is closed, and the next one opens")
    func anUnsavedLegDoesNotStopTheMeasure() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await stub.walkTurningIntoARun()
        store.leg.totals = WatchActivityTotals(elapsed: 60, steps: 90, distanceMeters: 70, activeCalories: 5)
        stub.finishError = StubError()

        await store.splitIfDue(at: due)
        stub.finishError = nil
        // The run's builder, counting from the boundary.
        store.leg.totals = WatchActivityTotals(elapsed: 60, steps: 160, distanceMeters: 180, activeCalories: 9)

        #expect(stub.startedLegs.count == 2)
        #expect(stub.startedLegs.last?.configuration.activityType == .running)
        #expect(store.sessionHandle?.sessionID == stub.handleIDs.last)
        #expect(store.unsavedLegs.count == 1)
        // The sport changed and the measure goes on: nothing to tell.
        #expect(store.lastError == nil)
        // Counted once (#1360): the walk as a finished leg, the run in flight.
        let now = stub.clock.now
        let legs = store.allLegs(at: now)
        #expect(legs.map(\.activity) == [.walking, .running])
        #expect(legs.first?.end == base.addingTimeInterval(60))
        let outing = WatchActivityTotals.of(legs, at: now)
        #expect(outing.elapsed == now.timeIntervalSince(base))
        #expect(outing.distanceMeters == 250)
        #expect(outing.steps == 250)
    }

    @Test("« Arrêter » saves the leg a change of sport left unsaved")
    func stopSavesTheUnsavedLeg() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await stub.walkTurningIntoARun()
        stub.finishError = StubError()
        await store.splitIfDue(at: due)
        stub.finishError = nil

        await store.stop()

        let ended = try #require(store.state.ended)
        #expect(ended.saveFailed == false)
        #expect(ended.metrics.legs.count == 2)
        // The walk's refused save, the run's, then the walk's again.
        #expect(stub.finishCalls == 3)
        #expect(store.unsavedLegs.isEmpty)
    }

    @Test("« Réessayer » saves it when Santé still refused at the end")
    func retrySavesTheUnsavedLeg() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await stub.walkTurningIntoARun()
        stub.finishError = StubError()
        await store.splitIfDue(at: due)
        await store.stop()
        let refused = try #require(store.state.ended)
        #expect(refused.saveFailed)
        #expect(store.unsavedLegs.count == 1)
        stub.finishError = nil

        await store.retrySave()

        let ended = try #require(store.state.ended)
        #expect(ended.saveFailed == false)
        #expect(store.unsavedLegs.isEmpty)
        #expect(store.sessionHandle == nil)
        #expect(store.lastError == nil)
    }

    // MARK: - A save that landed after its deadline (#1715)

    @Test("A leg whose save was given up on and landed since is not saved a second time")
    func aLegSanteTookInTheEndIsRecognised() async throws {
        let stub = WorkoutHealthKitStub()
        stub.expireFirstSaveWaits(1)
        let store = await stub.walkTurningIntoARun()
        hangOnce(stub)
        await store.splitIfDue(at: due)
        try #require(store.unsavedLegs.count == 1)
        // The walk's save lands after its deadline: Santé holds the walk,
        // and its builder refuses a second save for good.
        stub.savedLegs = [try #require(store.finishedLegs.first)]
        stub.finishHold = { [stub] in
            if stub.finishCalls >= 1 { stub.finishError = StubError() }
        }

        await store.stop()

        let ended = try #require(store.state.ended)
        #expect(ended.saveFailed == false)
        #expect(stub.finishCalls == 1, "the run alone")
        #expect(store.unsavedLegs.isEmpty)
    }

    @Test("« Réessayer » recognises the last leg when its save landed after the deadline")
    func retryRecognisesTheLastLeg() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        stub.clock.advance(by: 60)
        stub.finishError = StubError()
        await store.stop()
        let refused = try #require(store.state.ended)
        try #require(refused.saveFailed)
        // Santé holds the walk after all; its builder still refuses.
        stub.savedLegs = refused.metrics.legs

        await store.retrySave()

        let ended = try #require(store.state.ended)
        #expect(ended.saveFailed == false)
        #expect(stub.finishCalls == 1)
        #expect(store.sessionHandle == nil)
        #expect(store.lastError == nil)
    }

    @Test("With neither a saved leg nor a next one, the outing goes on and « Arrêter » saves the leg")
    func neitherClosedNorOpened() async throws {
        let stub = WorkoutHealthKitStub()
        let store = await stub.walkTurningIntoARun()
        stub.finishError = StubError()
        stub.startError = StubError()

        await store.splitIfDue(at: due)

        _ = try #require(store.state.activeMetrics)
        #expect(store.sessionHandle == nil)
        #expect(store.lastError?.step == .record)
        stub.finishError = nil
        await store.stop()
        let ended = try #require(store.state.ended)
        #expect(ended.saveFailed == false)
        #expect(store.unsavedLegs.isEmpty)
    }
}

/// One deadline for the two steps of a change of sport (#1716).
extension WatchBoundedSportChangeTests {
    @Test(
        "The next leg's opening waits for what the closing left of the deadline, five seconds at least",
        arguments: [(20.0, Duration.seconds(40)), (50.0, .seconds(10)), (58.0, .seconds(5)), (100.0, .seconds(5))]
    )
    func openingWaitsForWhatIsLeft(closingTook: TimeInterval, left: Duration) async throws {
        let stub = WorkoutHealthKitStub()
        let waits = WaitsAsked()
        stub.deadline = { limit in
            await waits.note(limit)
            await never()
        }
        let store = await stub.walkTurningIntoARun()
        // The closing leg's save takes its time, then answers.
        stub.finishHold = { [stub] in
            stub.finishHold = nil
            stub.clock.advance(by: closingTook)
        }

        await store.splitIfDue(at: WorkoutHealthKitStub.runDue)

        let closing = try #require(waits.limits.firstIndex(of: WatchWorkoutStore.saveDeadline))
        try #require(waits.limits.count > closing + 1)
        #expect(waits.limits[closing + 1] == left)
        #expect(store.sessionHandle?.sessionID == stub.handleIDs.last)
    }
}

/// Every wait the store asked for, in order.
@MainActor private final class WaitsAsked {
    private(set) var limits: [Duration] = []

    func note(_ limit: Duration) {
        limits.append(limit)
    }
}

/// How many save waits a test still lets run out.
@MainActor private final class SaveWaits {
    private var left: Int

    init(expiring count: Int) {
        left = count
    }

    func nextExpires() -> Bool {
        guard left > 0 else { return false }
        left -= 1
        return true
    }
}

extension WorkoutHealthKitStub {
    /// When the run `walkTurningIntoARun` detects has held long enough to
    /// be recorded.
    static let runDue = ManualClock.origin.addingTimeInterval(60 + GaitTracking.minimumRunDuration)

    /// A walk two minutes in, with a run detected at 60 s waiting to be cut.
    func walkTurningIntoARun() async -> WatchWorkoutStore {
        let store = makeStore()
        await store.start(activity: .walking)
        clock.advance(by: 120)
        store.detection.ingest(motionEstimate(startDate: ManualClock.origin.addingTimeInterval(60), running: true))
        return store
    }

    /// Lets the first `count` waits of `saveDeadline` run out; every other
    /// wait never ends. For calls that never answer, one after the other: a
    /// call that answers would race a wait that runs out. Before the store
    /// is made, which keeps the wait it was given.
    func expireFirstSaveWaits(_ count: Int) {
        let waits = SaveWaits(expiring: count)
        deadline = { limit in
            guard limit == WatchWorkoutStore.saveDeadline, await waits.nextExpires() else { return await never() }
        }
    }
}
