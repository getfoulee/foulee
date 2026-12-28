import Clocks
import Dependencies
import FouleeHealth
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// A save Santé refused keeps the outing (#1448): « Réessayer » writes it
/// again instead of the outing being lost with the screen.
@Suite("ActiveSessionStore retry")
struct ActiveSessionStoreRetryTests {
    private let frozen = Date(timeIntervalSince1970: 1_700_000_000)

    nonisolated private struct Refused: Error {}

    @Test("« Réessayer » saves the outing Santé refused, and clears the failure")
    func retrySavesTheHeldOuting() async throws {
        let attempts = LockedRef<[SessionRecord]>([])
        let refuses = LockedRef(true)
        try await withDependencies {
            $0.date = .constant(frozen)
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.saveWorkout = { outing, _ in
                attempts.set(attempts.value + [outing])
                if refuses.value { throw Refused() }
            }
            $0.healthWorkouts.recentWorkouts = { _ in [] }
        } operation: {
            let store = ActiveSessionStore()
            store.start(activity: .running)
            await store.stop()
            let failure = try #require(store.lastError)
            #expect(failure.step == .save)
            let held = try #require(store.state.finishedSession)

            refuses.set(false)
            await store.retrySave()

            #expect(store.lastError == nil)
            #expect(!store.isSaving)
            #expect(attempts.value.count == 2)
            #expect(attempts.value.last == held)
            #expect(store.state.finishedSession == held)
        }
    }

    @Test("A retry that fails again keeps the outing and says so")
    func retryFailsAgain() async throws {
        let attempts = LockedRef(0)
        try await withDependencies {
            $0.date = .constant(frozen)
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.saveWorkout = { _, _ in
                attempts.set(attempts.value + 1)
                throw Refused()
            }
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            await store.stop()
            await store.retrySave()

            #expect(attempts.value == 2)
            #expect(store.lastError?.step == .save)
            _ = try #require(store.state.finishedSession)
        }
    }

    /// The outing as Santé gives it back once written.
    nonisolated private static func summary(of outing: SessionRecord) -> WorkoutSummary {
        let end = outing.endedAt ?? outing.startedAt
        return WorkoutSummary(
            id: UUID(),
            startedAt: outing.startedAt,
            endedAt: end,
            durationSeconds: end.timeIntervalSince(outing.startedAt),
            distanceKm: 0,
            activeCalories: 0,
            sourceName: "Foulée"
        )
    }

    @Test("« Réessayer » writes nothing when the save given up on has landed since (#1703)")
    func retryFindsTheLateSave() async throws {
        let clock = TestClock()
        let written = LockedRef<[SessionRecord]>([])
        let (late, answer) = AsyncStream<Void>.makeStream()
        try await withDependencies {
            $0.date = .constant(frozen)
            $0.pedometer = .testValue
            $0.continuousClock = clock
            $0.healthWorkouts.saveWorkout = { outing, _ in
                // The first write answers after its deadline, not never.
                if written.value.isEmpty { for await _ in late { break } }
                written.set(written.value + [outing])
            }
            $0.healthWorkouts.recentWorkouts = { _ in written.value.map(Self.summary) }
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            let stopped = LockedRef(false)
            Task {
                await store.stop()
                stopped.set(true)
            }
            await clock.advance(by: ActiveSessionStore.saveDeadline, until: stopped.value)
            #expect(store.lastError?.cause == .timedOut)
            let held = try #require(store.state.finishedSession)
            try #require(written.value.isEmpty)

            // Santé answers the write the store gave up on.
            answer.yield()
            for _ in 0..<1_000 where written.value.isEmpty { await Task.yield() }
            try #require(written.value == [held])

            await store.retrySave()

            #expect(written.value == [held])
            #expect(store.lastError == nil)
            #expect(!store.isSaving)
        }
    }

    @Test("« Réessayer » writes nothing while Santé cannot be read, and stays")
    func retryDoesNotWriteBlind() async throws {
        let attempts = LockedRef(0)
        try await withDependencies {
            $0.date = .constant(frozen)
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.saveWorkout = { _, _ in
                attempts.set(attempts.value + 1)
                throw Refused()
            }
            $0.healthWorkouts.recentWorkouts = { _ in throw Refused() }
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            await store.stop()
            try #require(attempts.value == 1)

            await store.retrySave()

            #expect(attempts.value == 1)
            #expect(store.lastError?.step == .save)
            #expect(!store.isSaving)
            _ = try #require(store.state.finishedSession)
        }
    }

    @Test("Nothing is written again once Santé has the outing")
    func noRetryAfterASave() async {
        let attempts = LockedRef(0)
        await withDependencies {
            $0.date = .constant(frozen)
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.saveWorkout = { _, _ in attempts.set(attempts.value + 1) }
            $0.healthWorkouts.recentWorkouts = { _ in [] }
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            await store.stop()
            await store.retrySave()

            #expect(attempts.value == 1)
            #expect(store.lastError == nil)
        }
    }
}

/// The screen draws the clock itself (#1479): the store tells it when the
/// clock started and redraws the rest only every few seconds.
@Suite("ActiveSessionStore clock")
struct ActiveSessionStoreClockTests {
    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("The clock's basis follows the outing: set running, cleared paused, shifted on resume")
    func clockBasis() async throws {
        let now = LockedRef(start)
        await withDependencies {
            $0.date = DateGenerator { now.value }
            $0.pedometer = .testValue
            $0.healthWorkouts = .testValue
            $0.continuousClock = TestClock()
        } operation: {
            let store = ActiveSessionStore()
            #expect(store.clockBasis == nil)
            store.start()
            #expect(store.clockBasis == start)

            now.set(start.addingTimeInterval(60))
            await store.pause()
            #expect(store.clockBasis == nil)

            // Two minutes paused: the clock resumes at 1:00, not 3:00.
            now.set(start.addingTimeInterval(180))
            store.resume()
            #expect(store.clockBasis == start.addingTimeInterval(120))

            await store.stop()
            #expect(store.clockBasis == nil)
        }
    }

    @Test("The tick redraws every few seconds and at the end of « Annuler »")
    func redrawSteps() {
        #expect(!ActiveSessionStore.redraws(from: 1, to: 2))
        #expect(ActiveSessionStore.redraws(from: 4.9, to: 5.9))
        #expect(ActiveSessionStore.redraws(from: 9.5, to: 10.5))
        #expect(!ActiveSessionStore.redraws(from: 61, to: 62))
    }
}
