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
            $0.healthWorkouts.saveWorkout = { outing in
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
            $0.healthWorkouts.saveWorkout = { _ in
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

    @Test("Nothing is written again once Santé has the outing")
    func noRetryAfterASave() async {
        let attempts = LockedRef(0)
        await withDependencies {
            $0.date = .constant(frozen)
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.saveWorkout = { _ in attempts.set(attempts.value + 1) }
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
