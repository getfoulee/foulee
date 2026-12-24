import Clocks
import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// « Démarrer sur ma Watch » answers at once and says what became of the tap
/// (#911).
@Suite("Watch start from the iPhone")
struct WatchStartTests {
    nonisolated private struct Refused: Error {}

    private func store(refuses: Bool = false) -> MirroredSessionStore {
        withDependencies {
            $0.continuousClock = ImmediateClock()
            $0.date = .constant(Date(timeIntervalSince1970: 0))
            $0.mirroredWorkout = MirroredWorkoutClient(
                events: { AsyncStream { $0.finish() } },
                send: { _ in },
                startWatchSession: { _ in if refuses { throw Refused() } },
                isWatchAppInstalled: { true }
            )
        } operation: {
            MirroredSessionStore()
        }
    }

    @Test("A refused start says so at once")
    func refused() async {
        let store = store(refuses: true)
        await store.startOnWatch(.running)
        #expect(store.watchStart == .failed)

        store.clearWatchStartFailure()
        #expect(store.watchStart == .idle)
    }

    @Test("No mirror within the delay: the start failed")
    func timesOut() async {
        let store = store()
        await store.startOnWatch(.running)
        #expect(store.watchStart == .failed)
    }

    @Test("A mirror within the delay opens the session once, and nothing fails")
    func mirrorArrives() async {
        let store = store()
        store.apply(.started(MirroredSession(startedAt: Date(timeIntervalSince1970: 0), activity: .running)))

        await store.startOnWatch(.running)

        #expect(store.watchStart == .starting)
        #expect(store.takeWatchStart())
        #expect(!store.takeWatchStart())
        #expect(store.watchStart == .idle)
    }
}
