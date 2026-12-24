import Clocks
import Dependencies
import FouleeDomain
import FouleeLiveActivityModel
import Foundation
import Testing
@testable import Foulee

/// « Pause » / « Reprendre » from the Lock Screen, the Dynamic Island and Siri
/// (#1317): the intents reach the outing through `OutingPauseControl`, which
/// is what is driven here, with fake outings and with the real stores.
@MainActor
@Suite("Pause from the Lock Screen")
struct OutingPauseControlTests {
    /// An outing that answers what it is told to, and remembers what it was asked.
    private final class FakeOuting: PausableOuting {
        var answer: OutingPauseOutcome?
        private(set) var asked: [Bool] = []

        init(answer: OutingPauseOutcome?) {
            self.answer = answer
        }

        func setPaused(_ paused: Bool) async -> OutingPauseOutcome? {
            asked.append(paused)
            return answer
        }
    }

    @Test("With no outing under way, nothing is paused")
    func noOuting() async {
        let control = OutingPauseControl()
        #expect(await control.setPaused(true) == nil)
        control.register(FakeOuting(answer: nil))
        #expect(await control.setPaused(true) == nil)
    }

    @Test("The iPhone's outing, registered at its start, answers before the mirror")
    func newestFirst() async throws {
        let control = OutingPauseControl()
        let mirror = FakeOuting(answer: .changed)
        let phone = FakeOuting(answer: .changed)
        control.register(mirror)
        control.register(phone)

        #expect(await control.setPaused(true) == .changed)
        #expect(phone.asked == [true])
        #expect(mirror.asked.isEmpty)

        // The phone idle again: the mirror's outing is the one reached.
        phone.answer = nil
        #expect(await control.setPaused(false) == .changed)
        #expect(mirror.asked == [false])
    }

    @Test("Registering the same outing twice asks it once")
    func registeredOnce() async {
        let control = OutingPauseControl()
        let outing = FakeOuting(answer: .changed)
        control.register(outing)
        control.register(outing)
        _ = await control.setPaused(true)
        #expect(outing.asked == [true])
    }

    @Test("A store gone with its screen is no longer asked")
    func heldWeakly() async throws {
        let control = OutingPauseControl()
        var outing: FakeOuting? = FakeOuting(answer: .changed)
        control.register(try #require(outing))
        outing = nil
        #expect(await control.setPaused(true) == nil)
    }

    @Test("The iPhone's outing pauses and resumes, once each")
    func phoneOuting() async throws {
        let frozen = Date(timeIntervalSince1970: 1_700_000_000)
        try await withDependencies {
            $0.date = .constant(frozen)
            $0.pedometer = .testValue
            $0.healthWorkouts = .testValue
            $0.continuousClock = TestClock()
        } operation: {
            let store = ActiveSessionStore()
            #expect(await store.setPaused(true) == nil)

            store.start()
            #expect(store.liveActivityAttributes(minutesGoal: 30).offersPause)
            #expect(await store.setPaused(false) == .unchanged)
            #expect(await store.setPaused(true) == .changed)
            _ = try #require(store.state.pausedSession)
            #expect(await store.setPaused(true) == .unchanged)
            #expect(await store.setPaused(false) == .changed)
            #expect(store.state == .active(SessionRecord(startedAt: frozen)))
        }
    }

    @Test("The Apple Watch's outing is asked to pause; a Garmin's cannot be")
    func mirroredOuting() async {
        let sent = LockedRef<[MirrorCommand]>([])
        let store = withDependencies {
            $0.mirroredWorkout = .testValue
            $0.mirroredWorkout.send = { command in sent.set(sent.value + [command]) }
            $0.date = .constant(Date(timeIntervalSince1970: 1_754_000_000))
        } operation: {
            MirroredSessionStore()
        }
        let start = Date(timeIntervalSince1970: 1_754_000_000)
        #expect(await store.setPaused(true) == nil)

        store.apply(.started(MirroredSession(startedAt: start, activity: .walking)))
        #expect(await store.setPaused(true) == .changed)
        #expect(await store.setPaused(false) == .changed)
        #expect(sent.value == [.pause, .resume])

        store.apply(.ended)
        store.apply(.garmin(SessionSnapshot(
            sentAt: start.addingTimeInterval(60),
            outingStartedAt: start.addingTimeInterval(60),
            activity: .walking,
            phase: .active,
            steps: 0,
            distanceMeters: 0,
            activeCalories: 0
        )))
        #expect(await store.setPaused(true) == .unavailable)
        #expect(sent.value == [.pause, .resume])
    }
}
