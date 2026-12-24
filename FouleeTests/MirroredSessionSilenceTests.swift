import Clocks
import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// When the phone stops believing a wrist that says nothing (#1590): the
/// bound ADR 0029 D5 sets in the other direction, read on the injected date
/// and waited for on the injected clock.
@Suite("Mirrored session silence")
struct MirroredSessionSilenceTests {
    private let base = Date(timeIntervalSince1970: 1_754_000_000)

    private func mirror(_ activity: SessionActivity, at offset: TimeInterval) -> MirroredSessionEvent {
        .started(MirroredSession(startedAt: base.addingTimeInterval(offset), activity: activity))
    }

    private func state(at offset: TimeInterval, steps: Int = 0, phase: SessionSnapshot.Phase = .active) -> SessionSnapshot {
        SessionSnapshot(
            sentAt: base.addingTimeInterval(offset),
            outingStartedAt: base,
            activity: .walking,
            phase: phase,
            steps: steps,
            distanceMeters: 0,
            activeCalories: 0
        )
    }

    private func snapshot(at offset: TimeInterval, steps: Int = 0, isEnded: Bool = false) -> MirroredSessionEvent {
        .snapshot(state(at: offset, steps: steps, phase: isEnded ? .ended : .active))
    }

    private func paused(at offset: TimeInterval) -> MirroredSessionEvent {
        .snapshot(state(at: offset, phase: .paused))
    }

    /// A store whose date is `now`'s, and whose waits run on `clock`.
    private func store(now: LockedRef<Date>, clock: TestClock<Duration>, events: [MirroredSessionEvent]) -> MirroredSessionStore {
        withDependencies {
            $0.mirroredWorkout = .testValue
            $0.mirroredWorkout.events = {
                AsyncStream { continuation in
                    events.forEach { continuation.yield($0) }
                    continuation.finish()
                }
            }
            $0.date = DateGenerator { now.value }
            $0.continuousClock = clock
        } operation: {
            MirroredSessionStore()
        }
    }

    @Test("Ten minutes without a word, a running outing is no longer announced; its session stays for its screen")
    func silentAfterTheBound() {
        let now = LockedRef(base)
        let store = store(now: now, clock: TestClock(), events: [])
        store.apply(mirror(.walking, at: 0))
        store.apply(snapshot(at: 5, steps: 100))

        now.set(base.addingTimeInterval(MirrorSilence.bound - 1))
        #expect(!store.checkSilence())
        #expect(store.isMirroring)
        #expect(store.announcedDevice == .appleWatch)

        now.set(base.addingTimeInterval(MirrorSilence.bound))
        #expect(store.checkSilence())
        #expect(store.isSilent)
        #expect(!store.isMirroring)
        #expect(store.announcedDevice == nil)
        #expect(store.session != nil)
        #expect(store.figures?.steps == 100)
        // Told once.
        #expect(!store.checkSilence())
    }

    @Test("The bound runs from the word's arrival, not from the date the wrist gave it")
    func boundRunsFromArrival() {
        let now = LockedRef(base.addingTimeInterval(3_600))
        let store = store(now: now, clock: TestClock(), events: [])
        // A batch HealthKit held back: stated an hour ago, heard now.
        store.apply(snapshot(at: 5))
        #expect(!store.checkSilence())
        #expect(store.isMirroring)
    }

    @Test("A pause is believed for fifteen minutes, no less than a running outing")
    func pausedOutingWaitsLonger() {
        let now = LockedRef(base)
        let store = store(now: now, clock: TestClock(), events: [])
        store.apply(paused(at: 5))

        now.set(base.addingTimeInterval(MirrorSilence.bound))
        #expect(!store.checkSilence())
        now.set(base.addingTimeInterval(MirrorSilence.pausedBound))
        #expect(store.checkSilence())
        #expect(!store.isMirroring)
    }

    @Test("The wrist's next word brings a silent outing back")
    func aWordEndsTheSilence() {
        let now = LockedRef(base)
        let store = store(now: now, clock: TestClock(), events: [])
        store.apply(snapshot(at: 5))
        now.set(base.addingTimeInterval(MirrorSilence.bound))
        store.checkSilence()

        store.apply(snapshot(at: MirrorSilence.bound + 2, steps: 900))
        #expect(!store.isSilent)
        #expect(store.isMirroring)
        #expect(store.figures?.steps == 900)
        // And the wait starts over from that word.
        now.set(base.addingTimeInterval(2 * MirrorSilence.bound - 1))
        #expect(!store.checkSilence())
    }

    @Test("The end of a silent outing clears it, silence included")
    func anEndClearsTheSilence() {
        let now = LockedRef(base)
        let store = store(now: now, clock: TestClock(), events: [])
        store.apply(snapshot(at: 5))
        now.set(base.addingTimeInterval(MirrorSilence.bound))
        store.checkSilence()

        store.apply(snapshot(at: MirrorSilence.bound + 2, isEnded: true))
        #expect(store.session == nil)
        #expect(!store.isSilent)
        #expect(!store.checkSilence())
    }

    @Test("Nothing mirrored, nothing goes silent")
    func idleIsNotSilent() {
        let store = store(now: LockedRef(base.addingTimeInterval(86_400)), clock: TestClock(), events: [])
        #expect(!store.checkSilence())
        #expect(!store.isSilent)
    }

    @Test("Observed, the store says the wrist went silent by itself once the bound has passed")
    func observedSilenceIsTold() async {
        let now = LockedRef(base)
        let clock = TestClock()
        let store = store(now: now, clock: clock, events: [mirror(.walking, at: 0), snapshot(at: 5)])
        let told = LockedRef<[Bool]>([])
        await store.observe { store in told.set(told.value + [store.isMirroring]) }
        #expect(told.value == [true, true])

        // Short of the bound, nothing is said.
        now.set(base.addingTimeInterval(MirrorSilence.bound - 60))
        await clock.advance(by: .seconds(MirrorSilence.bound - 60))
        #expect(told.value == [true, true])

        now.set(base.addingTimeInterval(MirrorSilence.bound))
        await clock.advance(by: .seconds(60))
        #expect(store.isSilent)
        #expect(told.value == [true, true, false])
    }
}
