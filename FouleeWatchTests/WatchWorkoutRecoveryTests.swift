import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// Cover for #554: a session that outlived the app is picked up, never
/// finished behind the wearer's back.
@Suite("Watch session recovery")
struct WatchWorkoutRecoveryTests {
    private func metrics(of store: WatchWorkoutStore) -> WatchWorkoutMetrics? {
        guard case .active(let metrics) = store.state else { return nil }
        return metrics
    }

    @Test("Without a session left running, nothing happens")
    func nothingToRecover() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()

        await store.recover()

        #expect(store.state == .idle)
        #expect(stub.recoverCalls == 1)
        #expect(stub.startCalls == 0)
        #expect(store.notice == nil)
    }

    @Test("A session picked up says « Séance reprise », a new one says nothing (#1332)")
    func pickedUpSessionSaysSo() async {
        let stub = WorkoutHealthKitStub()
        stub.recoverable = RecoverableSession(activity: .running, startedAt: stub.clock.now, elapsed: 0)
        let store = stub.makeStore()

        await store.recover()
        #expect(store.notice == .resumed)

        store.reset()
        #expect(store.notice == nil)
        await store.start(activity: .walking)
        #expect(store.notice == nil)
    }

    @Test("A session left running comes back on screen, its clock where it was")
    func sessionComesBack() async throws {
        let stub = WorkoutHealthKitStub()
        let clock = stub.clock
        // Twenty minutes in, one of them paused before the app died.
        let start = clock.now
        clock.advance(by: 1_200)
        stub.recoverable = RecoverableSession(activity: .running, startedAt: start, elapsed: 1_140)
        let store = stub.makeStore()

        await store.recover()
        await store.mirrorOffer?.value

        let shown = try #require(metrics(of: store))
        #expect(shown.activity == .running)
        #expect(shown.elapsed == 1_140)
        #expect(!store.isPaused)
        #expect(stub.startCalls == 0)
        #expect(stub.endCalls == 0)
        #expect(stub.mirrorOffers == 1)
        // No stamp, no outing to read back.
        #expect(stub.savedLegsAsked.isEmpty)
    }

    @Test("The legs saved before the app died count in the outing")
    func earlierLegsCount() async throws {
        let stub = WorkoutHealthKitStub()
        let clock = stub.clock
        let outing = UUID()
        let walk = WatchWorkoutSegment(
            id: UUID(),
            activity: .walking,
            start: clock.now,
            end: clock.now.addingTimeInterval(600),
            steps: 1_000,
            distanceMeters: 800,
            activeCalories: 40
        )
        clock.advance(by: 900)
        stub.savedLegs = [walk]
        stub.recoverable = RecoverableSession(
            activity: .running,
            startedAt: try #require(walk.end),
            leg: OutingLeg(outingID: outing, index: 1),
            elapsed: 300
        )
        let store = stub.makeStore()

        await store.recover()

        let shown = try #require(metrics(of: store))
        #expect(stub.savedLegsAsked == [outing])
        #expect(shown.legs.count == 2)
        #expect(shown.legs.first?.id == walk.id)
        #expect(shown.elapsed == 900)
        #expect(shown.steps == 1_000)
    }

    /// 5.3 km in 26 min 30 s, five minutes a kilometre, when the app died.
    @Test("A run picked up at 5.3 km times kilometre 6 alone, never the five behind it (#1577)")
    func kilometresResume() async throws {
        let stub = WorkoutHealthKitStub()
        let clock = stub.clock
        let start = clock.now
        clock.advance(by: 1_590)
        stub.recoverable = RecoverableSession(activity: .running, startedAt: start, elapsed: 1_590)
        let store = stub.makeStore()

        await store.recover()
        #expect(metrics(of: store)?.splits.isEmpty == true)

        // The builder's first batch: the leg as it stood.
        clock.advance(by: 3)
        store.leg.totals = WatchActivityTotals(elapsed: 1_593, steps: 8_000, distanceMeters: 5_310, activeCalories: 400)
        store.refreshActivityTotals(at: clock.now)
        #expect(metrics(of: store)?.splits.isEmpty == true)

        // 800 m further at the same pace: the sixth boundary is behind.
        clock.advance(by: 240)
        store.leg.totals = WatchActivityTotals(elapsed: 1_833, steps: 9_200, distanceMeters: 6_110, activeCalories: 460)
        store.refreshActivityTotals(at: clock.now)

        let splits = try #require(metrics(of: store)).splits
        let sixth = try #require(splits.first)
        #expect(splits.count == 1)
        #expect(sixth.kilometre == 6)
        #expect(abs(sixth.duration - 300) < 0.01)
        #expect(sixth.announcement == KilometreSplit(kilometre: 6, duration: 300).announcement)
    }

    @Test("A session paused when the app died comes back paused")
    func pausedSessionStaysPaused() async {
        let stub = WorkoutHealthKitStub()
        let clock = stub.clock
        let start = clock.now
        clock.advance(by: 600)
        stub.recoverable = RecoverableSession(activity: .walking, startedAt: start, elapsed: 300, isPaused: true)
        let store = stub.makeStore()

        await store.recover()
        clock.advance(by: 120)
        store.refreshActivityTotals(at: clock.now)

        #expect(store.isPaused)
        #expect(metrics(of: store)?.elapsed == 300)
    }

    @Test("Stopping a recovered outing saves its session")
    func recoveredSessionIsSaved() async {
        let stub = WorkoutHealthKitStub()
        let clock = stub.clock
        stub.recoverable = RecoverableSession(activity: .walking, startedAt: clock.now, elapsed: 0)
        let store = stub.makeStore()
        await store.recover()
        clock.advance(by: 600)

        await store.stop()

        #expect(stub.endCalls == 1)
        #expect(stub.finishCalls == 1)
        #expect(store.saveFailed == false)
    }

    @Test("A second launch signal recovers nothing more")
    func recoversOnce() async {
        let stub = WorkoutHealthKitStub()
        stub.recoverable = RecoverableSession(activity: .walking, startedAt: stub.clock.now, elapsed: 0)
        let store = stub.makeStore()

        await store.recover()
        await store.recover()
        await store.mirrorOffer?.value

        #expect(stub.recoverCalls == 1)
        #expect(stub.mirrorOffers == 1)
    }

    @Test("A start asked during a recovery waits for it, and starts nothing beside the session picked up (#1554)")
    func startDuringRecoveryStartsNothing() async {
        let stub = WorkoutHealthKitStub()
        stub.recoverable = RecoverableSession(activity: .running, startedAt: stub.clock.now, elapsed: 0)
        let store = stub.makeStore()
        var recorded: [SessionActivity] = []
        store.recordsStart = { activity, _ in recorded.append(activity) }
        var start: Task<Void, Never>?
        // The start arrives while Santé is still looking for the session.
        stub.recoverHold = {
            start = Task { await store.start(.plain(.walking)) }
            while !store.isStarting { await Task.yield() }
        }

        await store.recover()
        await start?.value

        #expect(stub.startCalls == 0)
        #expect(recorded.isEmpty)
        #expect(store.isStarting == false)
        #expect(metrics(of: store)?.activity == .running)
    }

    @Test("A start asked during a recovery that finds nothing starts after it (#1554)")
    func startDuringEmptyRecoveryStarts() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }
        var start: Task<Void, Never>?
        var startsBeforeTheAnswer: Int?
        stub.recoverHold = {
            start = Task { await store.start(.plain(.walking)) }
            while !store.isStarting { await Task.yield() }
            startsBeforeTheAnswer = stub.startCalls
        }

        await store.recover()
        await start?.value

        #expect(startsBeforeTheAnswer == 0)
        #expect(stub.startCalls == 1)
        #expect(metrics(of: store)?.activity == .walking)
    }

    @Test("A launch signal during a start recovers nothing beside it (#1554)")
    func recoveryDuringStartIsDropped() async {
        let stub = WorkoutHealthKitStub()
        stub.recoverable = RecoverableSession(activity: .running, startedAt: stub.clock.now, elapsed: 0)
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }
        // The signal arrives while Santé is asked for its authorization.
        stub.authHold = { await store.recover() }

        await store.start(.plain(.walking))

        #expect(stub.recoverCalls == 0)
        #expect(stub.startCalls == 1)
        #expect(metrics(of: store)?.activity == .walking)
    }

    @Test("A session that appeared while Santé was asked is not started over (#1554)")
    func stateIsReadAgainAfterAuthorization() async {
        let stub = WorkoutHealthKitStub()
        stub.recoverable = RecoverableSession(activity: .running, startedAt: stub.clock.now, elapsed: 0)
        let store = stub.makeStore()
        // Not through `start(_:)`, whose flag would hold the recovery back.
        stub.authHold = { await store.recover() }

        await store.start(activity: .walking)

        #expect(stub.recoverCalls == 1)
        #expect(stub.startCalls == 0)
        #expect(metrics(of: store)?.activity == .running)
    }

    @Test("A launch signal during a recovery waits for it")
    func secondSignalJoinsTheRecovery() async {
        let stub = WorkoutHealthKitStub()
        stub.recoverable = RecoverableSession(activity: .walking, startedAt: stub.clock.now, elapsed: 0)
        let store = stub.makeStore()
        var second: Task<Void, Never>?
        var asked = false
        var activeWhenJoined: Bool?
        stub.recoverHold = {
            second = Task {
                asked = true
                await store.recover()
                activeWhenJoined = store.state != .idle
            }
            while !asked { await Task.yield() }
        }

        await store.recover()
        await second?.value

        #expect(stub.recoverCalls == 1)
        #expect(activeWhenJoined == true)
    }
}

/// The leg's place in its outing after a relaunch (#1716).
extension WatchWorkoutRecoveryTests {
    @Test("The leg after the one picked up follows its index, whatever Santé gave back of the legs before")
    func legIndexFollowsTheRecoveredLeg() async {
        let stub = WorkoutHealthKitStub()
        let outing = UUID()
        stub.recoverable = RecoverableSession(
            activity: .walking, startedAt: stub.clock.now, leg: OutingLeg(outingID: outing, index: 2), elapsed: 0
        )
        // The two legs before it could not be read back.
        stub.savedLegs = nil
        let store = stub.makeStore()
        await store.recover()

        stub.clock.advance(by: 120)
        store.detection.ingest(motionEstimate(startDate: ManualClock.origin.addingTimeInterval(60), running: true))
        await store.splitIfDue(at: WorkoutHealthKitStub.runDue)

        #expect(stub.outingLegs.last == OutingLeg(outingID: outing, index: 3))
    }
}

/// A recovery Santé answers after `recoveryDeadline` (#1714).
extension WatchWorkoutRecoveryTests {
    @Test(
        "A start asked during a recovery that outlasts its deadline starts, and the session found late is saved beside it",
        .timeLimit(.minutes(1))
    )
    func startOutlastsALateRecovery() async {
        let stub = WorkoutHealthKitStub()
        stub.recoverable = RecoverableSession(activity: .running, startedAt: stub.clock.now, elapsed: 0)
        let answer = LateAnswer()
        stub.recoverHold = { await answer.wait() }
        let waits = RecoveryWaits()
        stub.deadline = { limit in
            guard limit == WatchWorkoutStore.recoveryDeadline, await waits.expire else { return await never() }
        }
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }

        // The launch's recovery is at work, Santé silent.
        let launch = Task { await store.recover() }
        await waitUntil { store.recovery != nil }
        stub.clock.advance(by: 30)
        // The start's own wait runs out.
        waits.expire = true
        await store.start(.plain(.walking))

        #expect(store.isStarting == false)
        #expect(stub.startCalls == 1)
        #expect(metrics(of: store)?.activity == .walking)

        // Santé answers after the deadline, the walk under way.
        answer.give()
        await launch.value
        await waitUntil { store.recovery == nil }
        #expect(metrics(of: store)?.activity == .walking)
        #expect(store.sessionHandle?.sessionID == stub.handleIDs.first, "the walk keeps its session")
        #expect(stub.finishCalls == 1, "the session found late is saved")
        #expect(store.notice == nil)
    }

    @Test("A session found after the deadline is picked up when nothing took the wrist", .timeLimit(.minutes(1)))
    func lateRecoveryOnAFreeWrist() async {
        let stub = WorkoutHealthKitStub()
        stub.recoverable = RecoverableSession(activity: .running, startedAt: stub.clock.now, elapsed: 0)
        let answer = LateAnswer()
        stub.recoverHold = { await answer.wait() }
        stub.deadline = { limit in
            guard limit == WatchWorkoutStore.recoveryDeadline else { return await never() }
        }
        let store = stub.makeStore()

        await store.recover()
        #expect(store.state == .idle)
        answer.give()
        await waitUntil { store.recovery == nil }

        #expect(metrics(of: store)?.activity == .running)
        #expect(stub.finishCalls == 0)
    }
}

/// An answer Santé gives when the test says so, whatever became of the task
/// waiting for it: a recovery given up on is cancelled, and still answers.
@MainActor private final class LateAnswer {
    private var waiting: CheckedContinuation<Void, Never>?

    func wait() async {
        await withCheckedContinuation { waiting = $0 }
    }

    func give() {
        waiting?.resume()
        waiting = nil
    }
}

/// Whether the waits of `recoveryDeadline` asked from now on run out.
@MainActor private final class RecoveryWaits {
    var expire = false
}

private extension WatchWorkoutStore {
    /// `nil` until the outing has ended.
    var saveFailed: Bool? {
        guard case .ended(_, let saveFailed) = state else { return nil }
        return saveFailed
    }
}
