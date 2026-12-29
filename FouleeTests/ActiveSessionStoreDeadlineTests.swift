import Clocks
import Dependencies
import FouleeHealth
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// « Arrêter » never waits for ever (#1573): what the system does not answer
/// is given up on, and the outing is saved without it or left with
/// « Réessayer ».
@Suite("ActiveSessionStore deadlines")
struct ActiveSessionStoreDeadlineTests {
    private let frozen = Date(timeIntervalSince1970: 1_700_000_000)

    /// What a store under test is given, and what it did with it.
    private struct Doubles {
        var motion = MotionActivityClient.testValue
        var session = PhoneWorkoutSessionClient.testValue
        var healthWorkouts = HealthWorkoutsClient.testValue
        var notifications = NotificationsClient.testValue
        let saved = LockedRef<[SessionRecord]>([])
        let discarded = LockedRef(0)

        init() {
            healthWorkouts.saveWorkout = { [saved] outing, _ in saved.set(saved.value + [outing]) }
            healthWorkouts.recentWorkouts = { _ in [] }
            session.discard = { [discarded] in discarded.set(discarded.value + 1) }
        }
    }

    /// A store one minute into an outing, on `doubles` and a clock the test
    /// moves.
    private func withOuting(
        _ doubles: Doubles,
        _ body: (ActiveSessionStore, TestClock<Duration>) async throws -> Void
    ) async rethrows {
        let now = LockedRef(frozen)
        let clock = TestClock()
        try await withDependencies {
            $0.date = DateGenerator { now.value }
            $0.pedometer = .testValue
            $0.healthWorkouts = doubles.healthWorkouts
            $0.motionActivity = doubles.motion
            $0.notifications = doubles.notifications
            $0.continuousClock = clock
            $0.phoneWorkoutSession = doubles.session
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            now.set(frozen.addingTimeInterval(60))
            try await body(store, clock)
        }
    }

    @Test("A motion history that never answers leaves the outing saved without a breakdown")
    func settleExpires() async throws {
        var doubles = Doubles()
        doubles.motion.history = { _, _ in await never() }
        let finished = LockedRef<[SessionRecord]>([])
        doubles.session.finish = { outing, _ in
            finished.set(finished.value + [outing])
            return true
        }
        try await withOuting(doubles) { store, clock in
            let stop = Task { await store.stop() }
            await clock.advance(by: ActiveSessionStore.saveDeadline, until: store.state.finishedSession != nil)
            await stop.value

            let recorded = try #require(store.state.finishedSession)
            #expect(recorded.elapsed == 60)
            #expect(recorded.stepsByActivity == nil)
            #expect(finished.value == [recorded])
            #expect(store.lastError == nil)
        }
    }

    @Test("A session that never finishes is dropped and the outing saved without it")
    func finishExpires() async throws {
        var doubles = Doubles()
        doubles.session.finish = { _, _ in await never() }
        try await withOuting(doubles) { store, clock in
            let stop = Task { await store.stop() }
            await clock.advance(by: ActiveSessionStore.saveDeadline, until: !doubles.saved.value.isEmpty)
            await stop.value

            let recorded = try #require(store.state.finishedSession)
            #expect(doubles.discarded.value == 1)
            #expect(doubles.saved.value == [recorded])
            #expect(store.lastError == nil)
            #expect(!store.isSaving)
        }
    }

    @Test("A session that never opens holds neither « Pause » nor « Arrêter »")
    func openingExpires() async throws {
        var doubles = Doubles()
        doubles.session.start = { _, _ in await never() }
        try await withOuting(doubles) { store, clock in
            let pause = Task { await store.pause() }
            let paused = LockedRef(false)
            Task {
                await pause.value
                paused.set(true)
            }
            await clock.advance(by: ActiveSessionStore.saveDeadline, until: paused.value)
            _ = try #require(store.state.pausedSession)

            await store.stop()
            let recorded = try #require(store.state.finishedSession)
            #expect(doubles.saved.value == [recorded])
            #expect(store.lastError == nil)
        }
    }

    @Test("A Santé that never answers leaves the end screen with « Réessayer », and the retry saves")
    func everythingExpires() async throws {
        var doubles = Doubles()
        let answers = LockedRef(false)
        doubles.motion.history = { _, _ in await never() }
        doubles.session.start = { _, _ in await never() }
        // The session dropped, a later finish finds none.
        doubles.session.finish = { _, _ in answers.value ? false : await never() }
        doubles.session.discard = { await never() }
        doubles.healthWorkouts.saveWorkout = { [saved = doubles.saved] outing, _ in
            guard answers.value else { return await never() }
            saved.set(saved.value + [outing])
        }
        try await withOuting(doubles) { store, clock in
            let stopped = LockedRef(false)
            Task {
                await store.stop()
                stopped.set(true)
            }
            await clock.advance(by: ActiveSessionStore.saveDeadline, until: stopped.value)

            let recorded = try #require(store.state.finishedSession)
            let failure = try #require(store.lastError)
            #expect(failure.step == .save)
            #expect(failure.cause == .timedOut)
            #expect(!store.isSaving)
            #expect(doubles.saved.value.isEmpty)

            answers.set(true)
            await store.retrySave()
            #expect(doubles.saved.value == [recorded])
            #expect(store.lastError == nil)
        }
    }

    @Test("The notification sheet left unanswered holds neither the stop nor the answer to the watch")
    func notificationPromptIsNotAwaited() async throws {
        var doubles = Doubles()
        let (asked, ask) = AsyncStream<Void>.makeStream()
        let readBack = LockedRef(0)
        doubles.notifications.requestAuthorization = {
            ask.yield()
            return await never()
        }
        doubles.healthWorkouts.recentWorkouts = { _ in
            readBack.set(readBack.value + 1)
            return []
        }
        try await withOuting(doubles) { store, _ in
            #expect(await store.perform(.stop))

            _ = try #require(store.state.finishedSession)
            // What follows the save has run: the widgets, the outing's best.
            #expect(readBack.value == 1)
            // The sheet is still asked for.
            for await _ in asked { break }
        }
    }
}

/// A call to the system that never answers.
nonisolated func never<T>() async -> T {
    await withUnsafeContinuation { (_: UnsafeContinuation<T, Never>) in }
}

extension TestClock where Duration == Swift.Duration {
    /// Moves the clock a `step` at a time until `done`: a deadline is a sleep
    /// taken on another task, which a single jump could run past before it
    /// starts. Gives up after an hour of steps, so a wait no deadline ends
    /// fails the test's expectations instead of hanging it.
    ///
    /// Each step yields many times to let the other tasks run, which costs
    /// seconds on a busy CI runner (#1660): a test that waits on deadlines
    /// steps by a whole deadline, and only one that watches the ticker steps
    /// by its second.
    ///
    /// The work a deadline releases gets a few turns of the main actor before
    /// the clock moves again: those are cheap, and each step spared is one
    /// the outing's ticker does not have to run through.
    func advance(by step: Duration = .seconds(1), until done: @autoclosure () -> Bool) async {
        for _ in 0..<3_600 where !done() {
            await advance(by: step)
            for _ in 0..<200 where !done() { await Task.yield() }
        }
    }
}
