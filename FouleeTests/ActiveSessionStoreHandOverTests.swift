import Clocks
import Dependencies
import FouleeHealth
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// An outing that ends without « Arrêter » is saved all the same (#1552):
/// when the watch starts a session of its own, and when the screen closes.
@Suite("ActiveSessionStore hand-over")
struct ActiveSessionStoreHandOverTests {
    private let frozen = Date(timeIntervalSince1970: 1_700_000_000)

    nonisolated private struct Refused: Error {}

    /// A session client that records what it is asked to finish.
    private func session(finishing finished: LockedRef<[SessionRecord]>) -> PhoneWorkoutSessionClient {
        PhoneWorkoutSessionClient(
            start: { _, _ in },
            pause: {},
            resume: {},
            finish: { outing in
                finished.set(finished.value + [outing])
                return true
            },
            recover: { nil }
        )
    }

    @Test("The watch taking over stops the outing, closes its session and hands back what Santé has")
    func handOverSavesTheOuting() async throws {
        let now = LockedRef(frozen)
        let finished = LockedRef<[SessionRecord]>([])
        try await withDependencies {
            $0.date = DateGenerator { now.value }
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.recentWorkouts = { _ in [] }
            $0.phoneWorkoutSession = session(finishing: finished)
        } operation: {
            let store = ActiveSessionStore()
            store.start(activity: .running)
            now.set(frozen.addingTimeInterval(2400))

            let outcome = await store.handOverToWatch()

            let outing = try #require(store.state.finishedSession)
            #expect(outing.elapsed == 2400)
            #expect(outing.endedAt == frozen.addingTimeInterval(2400))
            #expect(outing.activity == .running)
            #expect(outcome == .saved(outing))
            #expect(finished.value == [outing])
            #expect(store.lastError == nil)
        }
    }

    @Test("A paused outing is handed over at the length it had")
    func handOverSavesAPausedOuting() async throws {
        let now = LockedRef(frozen)
        let finished = LockedRef<[SessionRecord]>([])
        try await withDependencies {
            $0.date = DateGenerator { now.value }
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.recentWorkouts = { _ in [] }
            $0.phoneWorkoutSession = session(finishing: finished)
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            now.set(frozen.addingTimeInterval(600))
            await store.pause()
            now.set(frozen.addingTimeInterval(900))

            let outcome = await store.handOverToWatch()

            let outing = try #require(store.state.finishedSession)
            #expect(outing.elapsed == 600)
            #expect(outcome == .saved(outing))
            #expect(finished.value == [outing])
        }
    }

    @Test("An outing Santé refused is kept, for « Réessayer »")
    func handOverKeepsAnOutingSanteRefused() async throws {
        try await withDependencies {
            $0.date = .constant(frozen)
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.saveWorkout = { _ in throw Refused() }
        } operation: {
            let store = ActiveSessionStore()
            store.start()

            let outcome = await store.handOverToWatch()

            #expect(outcome == .kept)
            #expect(store.lastError?.step == .save)
            _ = try #require(store.state.finishedSession)
        }
    }

    @Test("Nothing is written when no outing had started")
    func handOverWithoutAnOuting() async {
        let finished = LockedRef<[SessionRecord]>([])
        let saved = LockedRef(0)
        await withDependencies {
            $0.date = .constant(frozen)
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.saveWorkout = { _ in saved.set(saved.value + 1) }
            $0.phoneWorkoutSession = session(finishing: finished)
        } operation: {
            let store = ActiveSessionStore()

            let outcome = await store.handOverToWatch()

            #expect(outcome == .nothingToSave)
            #expect(finished.value.isEmpty)
            #expect(saved.value == 0)
            #expect(store.state == .idle)
        }
    }

    @Test("A screen closing on an outing under way saves it before the store goes idle")
    func closeSavesTheOutingUnderWay() async {
        let now = LockedRef(frozen)
        let finished = LockedRef<[SessionRecord]>([])
        await withDependencies {
            $0.date = DateGenerator { now.value }
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.recentWorkouts = { _ in [] }
            $0.phoneWorkoutSession = session(finishing: finished)
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            now.set(frozen.addingTimeInterval(2400))

            await store.close()

            #expect(finished.value.map(\.elapsed) == [2400])
            #expect(finished.value.map(\.endedAt) == [frozen.addingTimeInterval(2400)])
            #expect(store.state == .idle)
        }
    }

    @Test("A screen closing on a finished outing writes nothing more")
    func closeAfterTheEndWritesNothing() async {
        let finished = LockedRef<[SessionRecord]>([])
        await withDependencies {
            $0.date = .constant(frozen)
            $0.pedometer = .testValue
            $0.continuousClock = TestClock()
            $0.healthWorkouts.recentWorkouts = { _ in [] }
            $0.phoneWorkoutSession = session(finishing: finished)
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            await store.stop()

            await store.close()

            #expect(finished.value.count == 1)
            #expect(store.state == .idle)
        }
    }
}
