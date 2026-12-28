import Clocks
import Dependencies
import FouleeDomain
import FouleeHealth
import FouleeLiveActivityModel
import Foundation
import Testing
@testable import Foulee

/// The iPhone's outing belongs to the process (#1571): it is taken back at
/// launch and steered with no screen mounted, and leaving a screen drops
/// nothing.
@Suite("SessionOwner")
struct SessionOwnerTests {
    private let frozen = Date(timeIntervalSince1970: 1_700_000_000)

    private func recovered(isPaused: Bool = false) -> RecoveredPhoneWorkout {
        RecoveredPhoneWorkout(
            startedAt: frozen.addingTimeInterval(-600),
            activity: .running,
            elapsed: 540,
            isPaused: isPaused
        )
    }

    /// An owner as the launch makes it, on a session double that gives back
    /// `recovered` and records what it finishes.
    private func withOwner(
        recovering recovered: RecoveredPhoneWorkout?,
        finished: LockedRef<[SessionRecord]> = LockedRef([]),
        _ body: (SessionOwner) async throws -> Void
    ) async rethrows {
        try await withDependencies {
            $0.date = .constant(frozen)
            var pedometer = PedometerClient.testValue
            pedometer.steps = { _, _ in 1_200 }
            $0.pedometer = pedometer
            $0.healthWorkouts.recentWorkouts = { _ in [] }
            $0.continuousClock = TestClock()
            var session = PhoneWorkoutSessionClient.testValue
            session.recover = { recovered }
            session.finish = { outing, _ in
                finished.set(finished.value + [outing])
                return true
            }
            $0.phoneWorkoutSession = session
        } operation: {
            try await body(SessionOwner())
        }
    }

    @Test("The launch takes back the outing iOS kept running, with no screen")
    func launchRecoversTheOuting() async throws {
        let swept = LockedRef(0)
        try await withOwner(recovering: recovered()) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: { swept.set(swept.value + 1) })

            // Answered once the recovery has ended.
            #expect(await owner.setPaused(false) == .unchanged)

            let session = try #require(owner.store.state.activeSession)
            #expect(session.startedAt == frozen.addingTimeInterval(-600))
            #expect(session.activity == .running)
            #expect(session.elapsed == 540)
            #expect(session.steps == 1_200)
            #expect(owner.isOnScreen)
            // Its Live Activity is still its own: nothing is swept.
            #expect(swept.value == 0)
        }
    }

    @Test("An outing recovered while paused comes back paused")
    func launchRecoversThePausedOuting() async throws {
        try await withOwner(recovering: recovered(isPaused: true)) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})

            #expect(await owner.setPaused(true) == .unchanged)
            let session = try #require(owner.store.state.pausedSession)
            #expect(session.elapsed == 540)
        }
    }

    @Test("Without an outing to take back, the orphan Live Activities are swept, once")
    func launchSweepsWhenNothingIsRecovered() async {
        let swept = LockedRef(0)
        await withOwner(recovering: nil) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: { swept.set(swept.value + 1) })
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: { swept.set(swept.value + 1) })

            #expect(await owner.setPaused(true) == nil)
            #expect(await !owner.perform(.pause))
            #expect(swept.value == 1)
            #expect(owner.store.state == .idle)
            #expect(!owner.isOnScreen)
        }
    }

    @Test("The Lock Screen and the wrist steer the recovered outing with no screen")
    func commandsReachTheOwner() async throws {
        let finished = LockedRef<[SessionRecord]>([])
        try await withOwner(recovering: recovered(), finished: finished) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})

            // Asked before the recovery has run: it waits for the outing.
            #expect(await owner.perform(.pause))
            _ = try #require(owner.store.state.pausedSession)
            #expect(await owner.setPaused(false) == .changed)
            _ = try #require(owner.store.state.activeSession)

            #expect(await owner.perform(.stop))
            let done = try #require(owner.store.state.finishedSession)
            #expect(finished.value.map(\.startedAt) == [done.startedAt])
            // The end screen is still due when the app is opened.
            #expect(owner.isOnScreen)
        }
    }

    @Test("The watch taking over saves the outing and leaves its screen, with no screen mounted (#1552)")
    func handsOverToTheWatch() async throws {
        let finished = LockedRef<[SessionRecord]>([])
        try await withOwner(recovering: recovered(), finished: finished) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})
            #expect(await owner.setPaused(false) == .unchanged)
            #expect(owner.isOnScreen)

            await owner.handOverToWatch()

            let saved = try #require(owner.handedOver)
            #expect(finished.value == [saved])
            #expect(!owner.isOnScreen)

            // The next start forgets it.
            owner.open()
            #expect(owner.handedOver == nil)
        }
    }

    @Test("Handing over with no outing started closes the screen on nothing")
    func handsOverNothing() async {
        await withOwner(recovering: nil) { owner in
            owner.open()
            await owner.handOverToWatch()
            #expect(owner.handedOver == nil)
            #expect(!owner.isOnScreen)
        }
    }

    @Test("A recovery that never answers does not hold a command for ever (#1573)")
    func commandsDoNotWaitForEver() async {
        let clock = TestClock()
        await withDependencies {
            $0.date = .constant(frozen)
            $0.continuousClock = clock
            var session = PhoneWorkoutSessionClient.testValue
            session.recover = { await never() }
            $0.phoneWorkoutSession = session
        } operation: {
            let owner = SessionOwner()
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})
            let answers = LockedRef<[Bool]>([])
            Task {
                let stopped = await owner.perform(.stop)
                let paused = await owner.setPaused(true) != nil
                answers.set([stopped, paused])
            }
            await clock.advance(by: SessionOwner.recoveryDeadline, until: !answers.value.isEmpty)

            // No outing was taken back in time: both are refused.
            #expect(answers.value == [false, false])
            #expect(owner.store.state == .idle)
        }
    }

    @Test("Leaving the screen of an outing under way drops nothing")
    func leavingKeepsTheOutingUnderWay() async throws {
        let finished = LockedRef<[SessionRecord]>([])
        try await withOwner(recovering: nil, finished: finished) { owner in
            owner.open()
            owner.store.start(activity: .walking)

            owner.leave()
            owner.screenClosed()

            _ = try #require(owner.store.state.activeSession)
            #expect(owner.isOnScreen)
            #expect(finished.value.isEmpty)
        }
    }

    @Test("The end screen left, the store returns to idle once the screen has closed")
    func leavingTheEndPutsTheOutingAway() async throws {
        try await withOwner(recovering: nil) { owner in
            owner.open()
            owner.store.start(activity: .walking)
            await owner.store.stop()

            owner.leave()
            #expect(!owner.isOnScreen)
            // The closing screen still draws the end.
            _ = try #require(owner.store.state.finishedSession)

            owner.screenClosed()
            #expect(owner.store.state == .idle)
        }
    }

    @Test("A start finds an idle store, even when the last screen never told it had closed")
    func openingPutsTheLastOutingAway() async {
        await withOwner(recovering: nil) { owner in
            owner.open()
            owner.store.start(activity: .walking)
            await owner.store.stop()
            owner.leave()

            owner.open()

            #expect(owner.store.state == .idle)
            #expect(owner.isOnScreen)
        }
    }
}
