import Clocks
import Dependencies
import FouleeHealth
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// « Arrêter » runs once (#1003): a tap that lands while the outing is being
/// saved must neither save it again nor count its time twice.
@Suite("ActiveSessionStore stop")
struct ActiveSessionStoreStopTests {
    private let frozen = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("A second « Arrêter » while the first is saving writes one outing, at its own length (#1003)")
    func stopRunsOnce() async {
        let now = LockedRef(frozen)
        let finished = LockedRef<[SessionRecord]>([])
        let saved = LockedRef<SessionRecord?>(nil)
        var healthWorkouts = HealthWorkoutsClient.testValue
        healthWorkouts.saveWorkout = { outing, _ in saved.set(outing) }
        let (entered, enter) = AsyncStream<Void>.makeStream()
        let (gate, release) = AsyncStream<Void>.makeStream()
        var motion = MotionActivityClient.testValue
        motion.history = { _, _ in
            enter.yield()
            for await _ in gate { break }
            return []
        }
        await withDependencies {
            $0.date = DateGenerator { now.value }
            $0.pedometer = .testValue
            $0.healthWorkouts = healthWorkouts
            $0.motionActivity = motion
            $0.continuousClock = TestClock()
            $0.phoneWorkoutSession = PhoneWorkoutSessionClient(
                start: { _, _ in },
                pause: {},
                resume: {},
                finish: { outing, _ in
                    finished.set(finished.value + [outing])
                    return true
                },
                recover: { nil }
            )
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            now.set(frozen.addingTimeInterval(60))
            let first = Task { await store.stop() }
            for await _ in entered { break }

            await store.stop()
            await store.pause()
            await store.cancel()
            #expect(store.state == .stopping(SessionRecord(
                startedAt: frozen, endedAt: frozen.addingTimeInterval(60), elapsed: 60
            )))

            release.yield()
            await first.value
            #expect(finished.value.count == 1)
            #expect(finished.value.first?.elapsed == 60)
            #expect(saved.value == nil)
        }
    }
}
