import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// Callbacks from a leg the store has already closed (issue #290).
///
/// Since issue #265 an outing opens one `HKWorkoutSession` per leg, and the
/// store is the delegate of every one of them. HealthKit hands a delegate the
/// object that is calling and nothing else, so « which leg is this about? » has
/// to be asked on every callback — and it was not.
///
/// It cost a real sortie. `HKError.errorAnotherWorkoutSessionStarted` is
/// delivered to the session that has just been *superseded*, so opening the
/// second leg makes the first fail **by design**. Foulée read that expected
/// failure as the death of the outing and ended it, on the second switch, on a
/// wrist, outdoors.
@Suite("Callbacks from an abandoned leg")
struct WatchAbandonedLegCallbackTests {
    private let base = ManualClock.origin

    private func estimate(_ activity: SessionActivity, at offset: TimeInterval) -> MotionActivityEstimate {
        motionEstimate(
            startDate: base.addingTimeInterval(offset),
            walking: activity == .walking,
            running: activity == .running
        )
    }

    /// A walk that became a run, cut at the boundary — two legs, so there is a
    /// closed one to impersonate.
    private func splitOuting(
        _ stub: WorkoutHealthKitStub
    ) async -> WatchWorkoutStore {
        let motion = FakeMotionSource()
        motion.isAvailable = true
        let store = stub.makeStore(detection: WatchActivityDetection(source: motion.source, pedometer: .inert))
        await store.start(activity: .walking)
        await waitUntil { motion.isStreaming }
        motion.deliver(estimate(.running, at: 60))
        await waitUntil {
            guard case .active(let metrics) = store.state else { return false }
            return metrics.activity == .running
        }
        await store.splitIfDue(at: base.addingTimeInterval(60 + WatchWorkoutStore.minimumRunDuration))
        #expect(stub.startedLegs.count == 2)
        return store
    }

    private func isActive(_ store: WatchWorkoutStore) -> Bool {
        if case .active = store.state { return true }
        return false
    }

    // MARK: - The failure that ended a real outing

    @Test("A failure from the leg just closed does not end the outing")
    func theSupersededLegIsIgnored() async {
        let stub = WorkoutHealthKitStub()
        let store = await splitOuting(stub)

        // What HealthKit does the moment the second leg opens.
        store.handleSessionFailure(
            "another session is starting",
            from: stub.handleIDs[0]
        )

        #expect(isActive(store), "the outing must survive its own leg being superseded")
        #expect(store.lastError == nil, "an expected failure must not reach the screen")
    }

    /// The second real outing lost to it (#836 opened the window): the next
    /// leg's session starts, then its sport is stamped, and HealthKit fails
    /// the superseded leg in between, while it is still the store's own.
    @Test("A failure from the closing leg, while the next one opens, does not end the outing")
    func theSupersededLegIsIgnoredMidChange() async throws {
        let stub = WorkoutHealthKitStub()
        let motion = FakeMotionSource()
        motion.isAvailable = true
        let store = stub.makeStore(detection: WatchActivityDetection(source: motion.source, pedometer: .inert))
        await store.start(activity: .walking)
        await waitUntil { motion.isStreaming }
        let (gate, release) = AsyncStream<Void>.makeStream()
        stub.metadataHold = {
            for await _ in gate { break }
        }
        motion.deliver(estimate(.running, at: 60))
        await waitUntil {
            guard case .active(let metrics) = store.state else { return false }
            return metrics.activity == .running
        }
        let split = Task { await store.splitIfDue(at: base.addingTimeInterval(60 + WatchWorkoutStore.minimumRunDuration)) }
        await waitUntil { stub.startedLegs.count == 2 }

        store.handleSessionFailure("another session is starting", from: stub.handleIDs[0])
        release.yield()
        release.finish()
        await split.value

        #expect(isActive(store), "the outing must survive the change of sport")
        #expect(store.lastError == nil)
        let current = try #require(stub.handleIDs.last)
        #expect(store.isCurrentLeg(session: current))
    }

    /// #1357: the next leg's builder is accepted as soon as it opens, while
    /// its mirror is still being offered. Until then the closed leg was both
    /// saved and in flight, its time counted twice — a running stretch longer
    /// than the kilometre it was run in, said aloud.
    @Test("While the next leg is offered to the phone, the outing's time is counted once")
    func theClosedLegIsNotCountedTwiceMidChange() async throws {
        let stub = WorkoutHealthKitStub()
        let motion = FakeMotionSource()
        motion.isAvailable = true
        let store = stub.makeStore(detection: WatchActivityDetection(source: motion.source, pedometer: .inert))
        await store.start(activity: .walking)
        await store.mirrorOffer?.value
        await waitUntil { motion.isStreaming }
        let (gate, release) = AsyncStream<Void>.makeStream()
        stub.mirrorHold = {
            for await _ in gate { break }
        }
        motion.deliver(estimate(.running, at: 60))
        await waitUntil {
            guard case .active(let metrics) = store.state else { return false }
            return metrics.activity == .running
        }
        let decided = base.addingTimeInterval(60 + WatchWorkoutStore.minimumRunDuration)
        let split = Task { await store.splitIfDue(at: decided) }
        await waitUntil { stub.mirrorOffers == 2 }

        let now = decided.addingTimeInterval(5)
        let during = WatchActivityTotals.of(store.allLegs(at: now), at: now)
        release.yield()
        release.finish()
        await split.value
        let after = WatchActivityTotals.of(store.allLegs(at: now), at: now)

        try #require(stub.startedLegs.count == 2)
        #expect(during.elapsed == after.elapsed)
        #expect(store.allLegs(at: now).count == 2)
    }

    @Test("A failure from the leg in flight still ends the outing")
    func theCurrentLegStillFails() async {
        let stub = WorkoutHealthKitStub()
        let store = await splitOuting(stub)

        store.handleSessionFailure("session interrompue", from: stub.handleIDs[1])

        #expect(isActive(store) == false)
        #expect(store.lastError?.detail == "session interrompue")
    }

    /// The path a test drives, and any failure that belongs to no session.
    @Test("An unattributed failure is still treated as the outing's")
    func anUnnamedFailureIsAccepted() async {
        let stub = WorkoutHealthKitStub()
        let store = await splitOuting(stub)

        store.handleSessionFailure("boom")

        #expect(isActive(store) == false)
        #expect(store.lastError?.detail == "boom")
    }

    // MARK: - The mirror never costs a sortie

    /// Issue #277. A phone that is off, unpaired or out of range refuses the
    /// mirror, and that must be invisible to the wrist: the walk is being
    /// measured perfectly well without it.
    @Test("A refused mirror leaves the outing recording")
    func aRefusedMirrorIsHarmless() async {
        let stub = WorkoutHealthKitStub()
        stub.mirrorError = StubError()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        await store.mirrorOffer?.value

        #expect(isActive(store))
        #expect(store.lastError == nil, "a phone problem must not reach the wrist")
        #expect(stub.mirrorOffers == 1)
    }

    /// #912: a locked or distant iPhone can take seconds to accept the mirror;
    /// the session is on screen without waiting for it.
    @Test("A slow mirror never holds the start")
    func aSlowMirrorDoesNotHoldTheStart() async {
        let stub = WorkoutHealthKitStub()
        let (gate, release) = AsyncStream<Void>.makeStream()
        stub.mirrorHold = {
            for await _ in gate { break }
        }
        let store = stub.makeStore()

        await store.start(activity: .walking)
        #expect(isActive(store))

        release.yield()
        release.finish()
        await store.mirrorOffer?.value
        #expect(stub.mirrorOffers == 1)
    }

    /// Each leg is a session of its own, so each one has to be offered again —
    /// a mirror does not outlive the session it was opened on.
    @Test("Every leg is offered to the phone, not just the first")
    func everyLegIsOffered() async {
        let stub = WorkoutHealthKitStub()
        _ = await splitOuting(stub)
        // Each offer runs in a task of its own, bounded by `Deadline` since
        // #1007: the first leg's may still be on its way when the second's
        // returns, so wait for the count rather than for one task.
        await waitUntil { stub.mirrorOffers == 2 }

        #expect(stub.startedLegs.count == 2)
    }

    // MARK: - The same hole on the metrics path

    @Test("Only the leg in flight is recognised, session and builder alike")
    func identityIsPerLeg() async {
        let stub = WorkoutHealthKitStub()
        let store = await splitOuting(stub)

        #expect(store.isCurrentLeg(session: stub.handleIDs[1]))
        #expect(store.isCurrentLeg(builder: stub.handleIDs[1]))
        // The leg closed at the boundary — its last delivery must not write
        // into the counters that now stand for the new one.
        #expect(store.isCurrentLeg(session: stub.handleIDs[0]) == false)
        #expect(store.isCurrentLeg(builder: stub.handleIDs[0]) == false)
    }

    /// The predicate is asserted above; that `ingest` actually *calls* it is
    /// not, and cannot be: `ingest(builder:)` takes an `HKLiveWorkoutBuilder`,
    /// a type no test can construct. So the wiring is checked the way
    /// `WatchScreenshotModeTests` checks its guards — by reading the source.
    ///
    /// Not belt-and-braces. Deleting the guard from `ingest` leaves every other
    /// test in this suite passing: verified by doing it.
    @Test("The metrics path is wired to the same filter")
    func ingestIsFiltered() throws {
        let source = try Self.strippedSource(at: "FouleeWatch/Session/WatchWorkoutStore.swift")
        let ingest = try #require(source.range(of: "func ingest(builder:"))
        let body = source[ingest.lowerBound...].prefix(400)
        #expect(body.contains("isCurrentLeg(builder: ObjectIdentifier(builder))"))
    }

    /// A source file with its comment lines dropped, so a scan matches code and
    /// not prose.
    private static func strippedSource(at path: String) throws -> String {
        let root = URL(filePath: #filePath)
            .deletingLastPathComponent()   // FouleeWatchTests/
            .deletingLastPathComponent()   // repository root
        return try String(contentsOf: root.appending(path: path), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// Between closing a leg and opening the next, `sessionHandle` is nil.
    /// Nothing may be accepted in that window either.
    @Test("With no session open, a named callback is refused")
    func nothingIsCurrentWithoutASession() async {
        let stub = WorkoutHealthKitStub()
        let store = await splitOuting(stub)
        let closed = stub.handleIDs[1]
        await store.stop()

        #expect(store.isCurrentLeg(session: closed) == false)
        #expect(store.isCurrentLeg(builder: closed) == false)
    }
}
