import Clocks
import Dependencies
import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import Foulee

nonisolated private let leftStart = Date(timeIntervalSince1970: 1_700_000_000)
/// The launch: ten minutes after the outing the kill left had started.
nonisolated private let launchedAt = leftStart.addingTimeInterval(600)

/// What HealthKit and CoreMotion answer to a launch, when the test says so.
nonisolated private struct Launch: Sendable {
    let journal = OutingJournal(
        directory: FileManager.default.temporaryDirectory.appending(path: "OutingJournal-\(UUID().uuidString)")
    )
    let clock = TestClock<Duration>()
    /// The outing the kill left: nine minutes and 1,5 km when last written.
    let left = OutingJournal.Underway(
        id: UUID(),
        session: SessionRecord(startedAt: leftStart, elapsed: 540, steps: 700, distanceMeters: 1_500, activity: .walking),
        writtenAt: leftStart.addingTimeInterval(540)
    )
    let recovered = RecoveredPhoneWorkout(startedAt: leftStart, activity: .walking, elapsed: 540, isPaused: true)
    /// Held until released: the session's recovery, the pedometer's count.
    let recovery = AsyncStream<Void>.makeStream()
    let count = AsyncStream<Void>.makeStream()
    let isCounting = LockedRef(false)
    let saved = LockedRef<[SessionRecord]>([])
    let refusesSaves = LockedRef(false)
    let swept = LockedRef(0)

    init() { journal.keep(left) }

    struct Refused: Error {}
}

/// A process over `launch`: its owner, before the launch's recovery.
private func inProcess(_ launch: Launch, _ body: (SessionOwner) async throws -> Void) async rethrows {
    defer { try? FileManager.default.removeItem(at: launch.journal.directory) }
    try await withDependencies {
        $0.date = .constant(launchedAt)
        $0.continuousClock = launch.clock
        $0.outingJournal = launch.journal
        var pedometer = PedometerClient.testValue
        pedometer.steps = { _, _ in
            launch.isCounting.set(true)
            for await _ in launch.count.stream { break }
            return 900
        }
        $0.pedometer = pedometer
        $0.healthWorkouts.recentWorkouts = { _ in [] }
        $0.healthWorkouts.saveWorkout = { record, _ in
            launch.saved.set(launch.saved.value + [record])
            if launch.refusesSaves.value { throw Launch.Refused() }
        }
        var session = PhoneWorkoutSessionClient.testValue
        session.recover = {
            for await _ in launch.recovery.stream { break }
            return launch.recovered
        }
        $0.phoneWorkoutSession = session
    } operation: {
        try await body(SessionOwner())
    }
}

/// The home's start, as `TodayScreen` makes it: the screen, then its `.task`.
private func startFromHome(_ owner: SessionOwner) -> Task<Void, Never> {
    owner.open()
    let screen = ActiveSessionScreen(
        minutesGoal: 20, activity: .running, store: owner.store, onDismiss: { _ in }, isReadyToStart: owner.isReadyToStart
    )
    return Task { await screen.startSession() }
}

/// A start made while the launch still looks for the outing a kill left
/// (#1709) waits for it, for a time, and never costs that outing.
@Suite("A start during the launch's recovery")
struct LaunchRecoveryStartTests {
    @Test("A start waits for the recovery, and shows the outing it takes back")
    func startWaitsForTheRecovery() async throws {
        let launch = Launch()
        launch.count.continuation.yield()
        try await inProcess(launch) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})
            let start = startFromHome(owner)
            for _ in 0..<50 { await Task.yield() }
            #expect(owner.store.state == .idle)
            #expect(launch.journal.underway() == launch.left)

            launch.recovery.continuation.yield()
            await start.value
            let session = try #require(owner.store.state.pausedSession)
            #expect(session.startedAt == leftStart)
            #expect(session.distanceMeters == 1_500)
            #expect(session.steps == 900)
            #expect(owner.isOnScreen)
            owner.store.reset()
        }
    }

    @Test("A recovery that answers after the deadline leaves the outing started since, and the one left is saved")
    func lateRecoveryLeavesTheNewOuting() async throws {
        let launch = Launch()
        launch.count.continuation.yield()
        try await inProcess(launch) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: { launch.swept.set(launch.swept.value + 1) })
            let start = startFromHome(owner)
            await launch.clock.advance(by: SessionOwner.recoveryDeadline, until: owner.store.state.activeSession != nil)
            await start.value

            launch.recovery.continuation.yield()
            await waitUntil { !launch.saved.value.isEmpty }
            let kept = try #require(launch.saved.value.first)
            #expect(kept.startedAt == leftStart)
            #expect(kept.distanceMeters == 1_500)
            #expect(launch.saved.value.count == 1)
            #expect(owner.store.state.activeSession?.startedAt == launchedAt)
            #expect(owner.store.state.activeSession?.activity == .running)
            #expect(launch.journal.underway()?.session.startedAt == launchedAt)
            #expect(launch.swept.value == 0)
            owner.store.reset()
        }
    }

    @Test("A screen left while the start waited starts nothing")
    func screenLeftStartsNothing() async {
        let launch = Launch()
        await inProcess(launch) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})
            let start = startFromHome(owner)
            for _ in 0..<50 { await Task.yield() }
            // Not through the task's cancellation, which can come later.
            owner.leave()
            var isOver = false
            Task {
                await start.value
                isOver = true
            }
            await launch.clock.advance(by: SessionOwner.recoveryDeadline, until: isOver)
            #expect(owner.store.state == .idle)
        }
    }

    @Test("A pedometer that answers after the deadline does not hold the outing: the steps are the journal's")
    func latePedometerDoesNotHoldTheOuting() async throws {
        let launch = Launch()
        launch.recovery.continuation.yield()
        try await inProcess(launch) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})
            await launch.clock.advance(by: ActiveSessionStore.sideDeadline, until: owner.store.state.pausedSession != nil)
            launch.count.continuation.yield()
            for _ in 0..<50 { await Task.yield() }
            let session = try #require(owner.store.state.pausedSession)
            #expect(session.steps == 700)
            #expect(session.distanceMeters == 1_500)
            owner.store.reset()
        }
    }

    @Test("An outing started while the pedometer counts keeps the store, and the one left is kept on disk")
    func adoptGivesWayToAStart() async {
        let launch = Launch()
        await inProcess(launch) { owner in
            let store = owner.store
            let adoption = Task { await store.adopt(launch.recovered, minutesGoal: 20) }
            await waitUntil { launch.isCounting.value }
            store.start(activity: .running)
            launch.count.continuation.yield()

            #expect(await !adoption.value)
            #expect(store.state.activeSession?.startedAt == launchedAt)
            #expect(launch.journal.underway()?.session.startedAt == launchedAt)
            #expect(launch.journal.unsaved().map(\.startedAt) == [leftStart])
            store.reset()
        }
    }

    @Test("The outings kept on disk leave out the one its own end screen still holds")
    func keptOutingsLeaveOutTheOneOnScreen() async throws {
        let launch = Launch()
        launch.refusesSaves.set(true)
        launch.journal.forgetUnderway()
        try await inProcess(launch) { owner in
            owner.open()
            owner.store.start(activity: .running)
            await owner.store.stop()
            _ = try #require(owner.store.state.finishedSession)
            #expect(launch.saved.value.count == 1)

            await owner.store.saveKeptOutings()
            #expect(launch.saved.value.count == 1)
            #expect(launch.journal.unsaved().count == 1)
            owner.store.reset()
        }
    }
}

/// The watch's mirror can come before the launch has taken back the iPhone's
/// outing (#1710): nothing is on screen then for it to end.
@Suite("The watch takes over during the launch's recovery")
struct LaunchRecoveryHandOverTests {
    @Test("An outing taken back while the watch records is saved and leaves its screen")
    func recoveredOutingGivesWay() async throws {
        let launch = Launch()
        launch.count.continuation.yield()
        let isWatchRecording = LockedRef(false)
        try await inProcess(launch) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, isWatchRecording: { isWatchRecording.value }, sweep: {})
            for _ in 0..<50 { await Task.yield() }
            // The mirror comes while HealthKit has not answered.
            isWatchRecording.set(true)
            launch.recovery.continuation.yield()

            await waitUntil { owner.handedOver != nil }
            let saved = try #require(owner.handedOver)
            #expect(saved.startedAt == leftStart)
            #expect(saved.distanceMeters == 1_500)
            #expect(launch.saved.value == [saved])
            #expect(!owner.isOnScreen)
            #expect(launch.journal.unsaved().isEmpty)
            owner.screenClosed()
        }
    }

    @Test("An outing taken back once the watch has stopped goes on")
    func recoveredOutingGoesOn() async throws {
        let launch = Launch()
        launch.count.continuation.yield()
        let isWatchRecording = LockedRef(true)
        try await inProcess(launch) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, isWatchRecording: { isWatchRecording.value }, sweep: {})
            for _ in 0..<50 { await Task.yield() }
            isWatchRecording.set(false)
            launch.recovery.continuation.yield()
            #expect(await owner.setPaused(true) == .unchanged)
            for _ in 0..<50 { await Task.yield() }
            _ = try #require(owner.store.state.pausedSession)
            #expect(owner.isOnScreen)
            #expect(launch.saved.value.isEmpty)
            owner.store.reset()
        }
    }
}
