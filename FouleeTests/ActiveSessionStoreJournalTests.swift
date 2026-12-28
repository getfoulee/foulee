import Clocks
import Dependencies
import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import Foulee

nonisolated private let journalStart = Date(timeIntervalSince1970: 1_700_000_000)
nonisolated private let journalRoute = (0..<3).map { Coordinate(latitude: 48.860 + Double($0) * 0.001, longitude: 2.330) }

nonisolated private struct Refused: Error {}

/// What a process sees of the system: the clock, the sensors, Santé.
nonisolated private struct World: Sendable {
    var now = LockedRef(journalStart)
    var clock = TestClock<Duration>()
    var fixes: AsyncStream<LocationFix>?
    var recovering: RecoveredPhoneWorkout?
    /// HealthKit cannot tell whether a session runs, as with the iPhone locked.
    var isSessionUnreadable = LockedRef(false)
    var save: @Sendable (SessionRecord, [LocationFix]) async throws -> Void = { _, _ in }
    var known: @Sendable () async throws -> [WorkoutSummary] = { [] }
}

private func temporaryJournal() -> OutingJournal {
    OutingJournal(directory: FileManager.default.temporaryDirectory.appending(path: "OutingJournal-\(UUID().uuidString)"))
}

private func forget(_ journal: OutingJournal) {
    try? FileManager.default.removeItem(at: journal.directory)
}

/// A process over `journal`: its owner as the launch makes it. The
/// pedometer counts 300 steps and 240 m in each stretch, the barometer
/// 12 m up and 3 m down.
private func inProcess<T>(
    over journal: OutingJournal,
    _ world: World = World(),
    _ body: (SessionOwner) async throws -> T
) async rethrows -> T {
    try await withDependencies {
        $0.date = DateGenerator { world.now.value }
        $0.continuousClock = world.clock
        $0.outingJournal = journal
        $0.pedometer = PedometerClient(
            isRhythmAvailable: { false },
            openStream: { start, handler in handler(PedometerReading(date: start, steps: 300, distanceMeters: 240)) },
            closeStream: {},
            steps: { _, _ in 320 }
        )
        $0.altitude = AltitudeClient { AsyncStream { $0.yield(Elevation(ascent: 12, descent: 3)) } }
        var location = LocationClient.testValue
        location.routeUpdates = { world.fixes ?? AsyncStream { $0.finish() } }
        $0.location = location
        $0.healthWorkouts.saveWorkout = world.save
        $0.healthWorkouts.recentWorkouts = { _ in try await world.known() }
        var session = PhoneWorkoutSessionClient.testValue
        session.recover = {
            if world.isSessionUnreadable.value { throw Refused() }
            return world.recovering
        }
        $0.phoneWorkoutSession = session
    } operation: {
        try await body(SessionOwner())
    }
}

/// Starts a walk in `owner` and waits for what the sensors measured.
private func startWalk(in owner: SessionOwner) async {
    owner.open()
    owner.store.start(activity: .walking)
    await waitUntil {
        guard let session = owner.store.state.activeSession else { return false }
        return session.distanceMeters == 240 && session.elevationGainMeters == 12
    }
}

/// The iPhone's outing is written to disk while it runs (#1572): a kill keeps
/// its totals and its route, and an outing Santé refused waits on disk until
/// Santé has it. A kill is a second owner built over the same directory.
@Suite("ActiveSessionStore journal")
struct ActiveSessionStoreJournalTests {
    @Test("An outing taken back after a kill keeps its distance, its climb and its route")
    func killKeepsTotalsAndRoute() async throws {
        let journal = temporaryJournal()
        defer { forget(journal) }
        let (fixes, feed) = AsyncStream.makeStream(of: LocationFix.self)
        var before = World()
        before.fixes = fixes
        let killed = await inProcess(over: journal, before) { owner in
            await startWalk(in: owner)
            feed.yield(LocationFix(journalRoute[0]))
            feed.yield(LocationFix(journalRoute[1]))
            await waitUntil { owner.store.route.count == 2 }
            // Ten seconds on: the tick writes the outing.
            before.now.set(journalStart.addingTimeInterval(10))
            await before.clock.advance(until: journal.underway()?.session.distanceMeters == 240)
            // Measured after the last write: the kill loses it.
            feed.yield(LocationFix(journalRoute[2]))
            await waitUntil { owner.store.route.count == 3 }
            return owner
        }

        var after = World()
        after.now.set(journalStart.addingTimeInterval(40))
        after.recovering = RecoveredPhoneWorkout(startedAt: journalStart, activity: .walking, elapsed: 38, isPaused: true)
        try await inProcess(over: journal, after) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})
            #expect(await owner.setPaused(true) == .unchanged)

            let session = try #require(owner.store.state.pausedSession)
            #expect(session.distanceMeters == 240)
            #expect(session.elevationGainMeters == 12)
            #expect(session.elevationLossMeters == 3)
            // The session's own time and the pedometer's own steps.
            #expect(session.elapsed == 38)
            #expect(session.steps == 320)
            #expect(owner.store.route == Array(journalRoute.prefix(2)))

            // It goes on from there, and leaves nothing once Santé has it.
            await owner.store.stop()
            #expect(owner.store.state.finishedSession?.distanceMeters == 240)
            #expect(owner.store.lastError == nil)
            #expect(journal.underway() == nil)
            #expect(journal.unsaved().isEmpty)
        }
        killed.store.reset()
    }

    @Test("A pause and a resume are written at once, and a cancelled outing leaves nothing")
    func pauseAndResumeAreWritten() async throws {
        let journal = temporaryJournal()
        defer { forget(journal) }
        let world = World()
        try await inProcess(over: journal, world) { owner in
            await startWalk(in: owner)
            #expect(try #require(journal.underway()).session.startedAt == journalStart)

            let pausedAt = journalStart.addingTimeInterval(4)
            world.now.set(pausedAt)
            await owner.store.pause()
            let paused = try #require(journal.underway())
            #expect(paused.session.distanceMeters == 240)
            #expect(paused.session.elapsed == 4)
            #expect(paused.pauses == [OutingJournal.Pause(start: pausedAt, end: nil)])

            let resumedAt = journalStart.addingTimeInterval(7)
            world.now.set(resumedAt)
            owner.store.resume()
            #expect(try #require(journal.underway()).pauses == [OutingJournal.Pause(start: pausedAt, end: resumedAt)])

            await owner.store.cancel()
            #expect(journal.underway() == nil)
            #expect(journal.unsaved().isEmpty)
        }
    }

    @Test("An outing Santé refused waits on disk until « Réessayer » lands it")
    func refusedOutingWaitsForTheRetry() async throws {
        let journal = temporaryJournal()
        defer { forget(journal) }
        let refuses = LockedRef(true)
        var world = World()
        world.save = { _, _ in if refuses.value { throw Refused() } }
        try await inProcess(over: journal, world) { owner in
            await startWalk(in: owner)
            world.now.set(journalStart.addingTimeInterval(120))
            await owner.store.stop()
            let held = try #require(owner.store.state.finishedSession)
            #expect(owner.store.lastError?.step == .save)
            #expect(journal.unsaved() == [held])

            refuses.set(false)
            await owner.store.retrySave()
            #expect(owner.store.lastError == nil)
            #expect(journal.unsaved().isEmpty)
            #expect(journal.underway() == nil)
        }
    }

    @Test("A session that cannot be read sweeps and ends nothing; the outing is taken back once it can be (#1708)")
    func unreadableSessionKeepsTheOuting() async throws {
        let journal = temporaryJournal()
        defer { forget(journal) }
        let before = World()
        let killed = await inProcess(over: journal, before) { owner in
            await startWalk(in: owner)
            before.now.set(journalStart.addingTimeInterval(90))
            await owner.store.pause()
            return owner
        }
        let kept = try #require(journal.underway())

        let swept = LockedRef(0)
        let saved = LockedRef(0)
        var after = World()
        after.now.set(journalStart.addingTimeInterval(120))
        after.save = { _, _ in saved.set(saved.value + 1) }
        after.recovering = RecoveredPhoneWorkout(startedAt: journalStart, activity: .walking, elapsed: 90, isPaused: true)
        after.isSessionUnreadable.set(true)
        await inProcess(over: journal, after) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: { swept.set(swept.value + 1) })
            #expect(await owner.setPaused(true) == nil)
            // What follows a recovery has had its turn.
            for _ in 0..<20 { await Task.yield() }
            #expect(swept.value == 0)
            #expect(journal.underway() == kept)
            #expect(journal.unsaved().isEmpty)

            // The app comes to the front, the iPhone unlocked.
            after.isSessionUnreadable.set(false)
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: { swept.set(swept.value + 1) })
            #expect(await owner.setPaused(true) == .unchanged)
            #expect(owner.store.state.pausedSession?.distanceMeters == 240)
            #expect(owner.isOnScreen)
            #expect(swept.value == 0)
            #expect(saved.value == 0)
            owner.store.reset()
        }
        killed.store.reset()
    }

    @Test("Another outing's journal is not taken back: it is saved, and the session starts from its own")
    func anotherOutingsJournalIsNotTakenBack() async throws {
        let journal = temporaryJournal()
        defer { forget(journal) }
        let before = World()
        let killed = await inProcess(over: journal, before) { owner in
            await startWalk(in: owner)
            before.now.set(journalStart.addingTimeInterval(90))
            await owner.store.pause()
            return owner
        }

        let saved = LockedRef<[SessionRecord]>([])
        let later = journalStart.addingTimeInterval(7_200)
        var after = World()
        after.now.set(later.addingTimeInterval(300))
        after.save = { outing, _ in saved.set(saved.value + [outing]) }
        after.recovering = RecoveredPhoneWorkout(startedAt: later, activity: .running, elapsed: 290, isPaused: true)
        try await inProcess(over: journal, after) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})
            await waitUntil { saved.value.count == 1 }

            let session = try #require(owner.store.state.pausedSession)
            #expect(session.startedAt == later)
            #expect(session.distanceMeters == 0)
            #expect(owner.store.route.isEmpty)
            #expect(saved.value.first?.startedAt == journalStart)
            // The session taken back is written from here on.
            #expect(try #require(journal.underway()).session.startedAt == later)
            owner.store.reset()
        }
        killed.store.reset()
    }
}

/// What the journal still holds when the app is launched with no outing to
/// take back (#1572).
@Suite("Outings kept for the next launch")
struct KeptOutingTests {
    @Test("The next launch saves the outing Santé refused, when the app was killed on its end screen")
    func nextLaunchSavesTheRefusedOuting() async throws {
        let journal = temporaryJournal()
        defer { forget(journal) }
        var before = World()
        before.save = { _, _ in throw Refused() }
        let killed = await inProcess(over: journal, before) { owner in
            await startWalk(in: owner)
            before.now.set(journalStart.addingTimeInterval(120))
            await owner.store.stop()
            return owner
        }
        let held = try #require(killed.store.state.finishedSession)
        #expect(journal.unsaved() == [held])

        let saved = LockedRef<[SessionRecord]>([])
        var after = World()
        after.now.set(journalStart.addingTimeInterval(3_600))
        after.save = { outing, _ in saved.set(saved.value + [outing]) }
        await inProcess(over: journal, after) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})
            await waitUntil { journal.unsaved().isEmpty }
            #expect(saved.value == [held])
            // Saved with no screen, and nothing of it left on disk.
            #expect(owner.store.state == .idle)
            #expect(!owner.isOnScreen)
            #expect(journal.underway() == nil)
        }
        killed.store.reset()
    }

    @Test("Santé is given the outing's route, at the stop and at the launch after a refusal (#1046)")
    func routeReachesSanté() async {
        let journal = temporaryJournal()
        defer { forget(journal) }
        let given = LockedRef<[[Coordinate]]>([])
        let (fixes, feed) = AsyncStream.makeStream(of: LocationFix.self)
        var before = World()
        before.fixes = fixes
        before.save = { _, route in
            given.set(given.value + [route.map(\.coordinate)])
            throw Refused()
        }
        let killed = await inProcess(over: journal, before) { owner in
            await startWalk(in: owner)
            // Not written yet when the outing stops: the stop writes them.
            for coordinate in journalRoute { feed.yield(LocationFix(coordinate)) }
            await waitUntil { owner.store.route.count == journalRoute.count }
            before.now.set(journalStart.addingTimeInterval(5))
            await owner.store.stop()
            return owner
        }
        #expect(given.value == [journalRoute])

        var after = World()
        after.now.set(journalStart.addingTimeInterval(3_600))
        after.save = { _, route in given.set(given.value + [route.map(\.coordinate)]) }
        await inProcess(over: journal, after) { owner in
            await owner.store.saveKeptOutings()
        }
        #expect(given.value == [journalRoute, journalRoute])
        #expect(await journal.unsavedRoute(startedAt: journalStart).isEmpty)
        killed.store.reset()
    }

    @Test("An outing abandoned on its end screen is not saved at the next launch")
    func abandonedOutingIsForgotten() async throws {
        let journal = temporaryJournal()
        defer { forget(journal) }
        var world = World()
        world.save = { _, _ in throw Refused() }
        try await inProcess(over: journal, world) { owner in
            await startWalk(in: owner)
            world.now.set(journalStart.addingTimeInterval(120))
            await owner.store.stop()
            _ = try #require(owner.store.state.finishedSession)
            #expect(journal.unsaved().count == 1)

            // « Abandonner »: the end screen is left.
            owner.leave()
            owner.screenClosed()
            #expect(owner.store.state == .idle)
            #expect(journal.unsaved().isEmpty)
            #expect(journal.underway() == nil)
        }
    }

    @Test("An outing Santé already has is forgotten without a second save")
    func launchDoesNotSaveTwice() async {
        let journal = temporaryJournal()
        defer { forget(journal) }
        let end = journalStart.addingTimeInterval(600)
        var record = SessionRecord(startedAt: journalStart, elapsed: 600, steps: 800)
        record.endedAt = end
        journal.keepUnsaved(record)

        let saved = LockedRef(0)
        var world = World()
        world.save = { _, _ in saved.set(saved.value + 1) }
        world.known = {
            [WorkoutSummary(
                id: UUID(), startedAt: journalStart, endedAt: end, durationSeconds: 600, distanceKm: 0, activeCalories: 30,
                sourceName: "Foulée"
            )]
        }
        await inProcess(over: journal, world) { owner in
            await owner.store.saveKeptOutings()
            #expect(saved.value == 0)
            #expect(journal.unsaved().isEmpty)
        }
    }

    @Test("While Santé cannot be read or refuses again, the outing stays on disk")
    func keptUntilSantéHasIt() async {
        let journal = temporaryJournal()
        defer { forget(journal) }
        var record = SessionRecord(startedAt: journalStart, elapsed: 600, steps: 800)
        record.endedAt = journalStart.addingTimeInterval(600)
        journal.keepUnsaved(record)

        let attempts = LockedRef(0)
        var locked = World()
        locked.known = { throw Refused() }
        locked.save = { _, _ in attempts.set(attempts.value + 1) }
        await inProcess(over: journal, locked) { owner in
            await owner.store.saveKeptOutings()
            #expect(attempts.value == 0)
        }
        #expect(journal.unsaved() == [record])

        var refusing = World()
        refusing.save = { _, _ in
            attempts.set(attempts.value + 1)
            throw Refused()
        }
        await inProcess(over: journal, refusing) { owner in
            await owner.store.saveKeptOutings()
            #expect(attempts.value == 1)
        }
        #expect(journal.unsaved() == [record])
    }

    @Test("An outing no session takes back is saved as it stood when last written")
    func leftOutingEndsWhereLastWritten() async throws {
        let journal = temporaryJournal()
        defer { forget(journal) }
        let before = World()
        let pausedAt = journalStart.addingTimeInterval(90)
        let killed = await inProcess(over: journal, before) { owner in
            await startWalk(in: owner)
            before.now.set(pausedAt)
            await owner.store.pause()
            return owner
        }

        let saved = LockedRef<[SessionRecord]>([])
        var after = World()
        after.now.set(journalStart.addingTimeInterval(7_200))
        after.save = { outing, _ in saved.set(saved.value + [outing]) }
        try await inProcess(over: journal, after) { owner in
            owner.recoverAtLaunch(minutesGoal: { 20 }, sweep: {})
            await waitUntil { saved.value.count == 1 && journal.unsaved().isEmpty }
            let record = try #require(saved.value.first)
            #expect(record.startedAt == journalStart)
            #expect(record.endedAt == pausedAt)
            #expect(record.elapsed == 90)
            #expect(record.distanceMeters == 240)
            #expect(record.elevationGainMeters == 12)
            #expect(journal.underway() == nil)
            #expect(owner.store.state == .idle)
        }
        killed.store.reset()
    }
}
