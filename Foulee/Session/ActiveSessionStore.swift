import Dependencies
import FouleeHealth
import FouleeDomain
import FouleeLiveActivityModel
import Foundation
import Observation
import WidgetKit

/// The iPhone's outing, whatever its sport: hears the sensors, keeps the
/// outing on disk while it runs, tells the watch and the Live Activity, and
/// saves the workout at the end. Held by `SessionOwner` for the process.
///
/// The elapsed time is `timer`'s, a `SessionClock` that leaves the pauses out;
/// the counters are `tally`'s. A failed save is kept as `lastError`
/// (`runOrTrap`), a call the outing can do without is only logged (`inTime`).
@Observable
final class ActiveSessionStore {
    nonisolated enum State: Equatable {
        case idle
        case active(SessionRecord)
        case paused(SessionRecord)
        /// « Arrêter » touched, the workout not yet saved (#1003): every
        /// command is refused until it lands, so a second tap writes nothing.
        case stopping(SessionRecord)
        case finished(SessionRecord)
    }

    private(set) var state: State = .idle
    private(set) var lastError: FailureNotice?
    /// Santé is writing the outing, at the end or on « Réessayer » (#1448):
    /// « OK » and « Réessayer » wait for its answer.
    private(set) var isSaving = false
    /// What the finished outing has best, once Santé has it (issue #531).
    private(set) var highlight: SessionHighlight?

    /// Fixes recorded since the outing started, drawn by the route map. Those
    /// of a pause are dropped: the line goes straight to the first fix after it.
    private(set) var route: [Coordinate] = []
    /// The outing's clock: stopped while idle, paused or over.
    private var timer = ActiveSessionStore.idleTimer
    /// When the clock would have read 0:00, while it runs (#1479): the screen
    /// draws the duration from it every second, so the store need not.
    /// `nil` while paused or over.
    var clockBasis: Date? { timer.basis }
    /// Read before the clock starts, for the calorie estimate (#1030).
    private var bodyMassKg: Double?
    /// What this outing goes without — a route, live steps — because iOS
    /// refused it (issue #611). Read once, when it starts.
    private(set) var degradedStates: [DegradedState] = []

    @ObservationIgnored
    @Dependency(\.pedometer) var pedometer

    @ObservationIgnored
    @Dependency(\.altitude) private var altitude

    @ObservationIgnored
    @Dependency(\.location) var location

    @ObservationIgnored @Dependency(\.healthWorkouts) var healthWorkouts
    @ObservationIgnored @Dependency(\.healthMetrics) private var healthMetrics

    /// The outing's `HKWorkoutSession` (#729), when HealthKit grants one.
    @ObservationIgnored
    @Dependency(\.phoneWorkoutSession) var workoutSession

    /// The session's opening, awaited before anything else asks it to act.
    @ObservationIgnored var sessionOpening: Task<Void, Never>?

    /// The session's own motion history, read once at `stop()` (issue #246).
    @ObservationIgnored
    @Dependency(\.motionActivity) var motionActivity

    @ObservationIgnored
    @Dependency(\.continuousClock) var clock

    @ObservationIgnored
    @Dependency(\.date) var date

    /// The announcements' voice (#1143).
    @ObservationIgnored @Dependency(\.speech) private var speech
    /// The live pace (#1211) and the kilometres announced (#1143); no
    /// kilometres for an outing picked up after a relaunch.
    private var pacing = OutingPace()
    /// The foot pod's pace, else the last few hundred metres'; `nil` before.
    var recentPace: TimeInterval? { stridePace ?? pacing.recent }
    /// The outing's elapsed time at its latest GPS fix (#1311), `nil` before
    /// the first: what tells « GPS faible » from a pace not known yet.
    private(set) var lastFixElapsed: TimeInterval?

    /// The last reading of a heart-rate sensor paired with the iPhone (#1222).
    var lastHeartRate: HeartRateReading?
    /// The last figures of a foot pod chosen in Réglages (#1223).
    var lastStride = RunningSensorReading()
    @ObservationIgnored var sensorTasks: [Task<Void, Never>] = []
    @ObservationIgnored @Dependency(\.liveHeartRate) var liveHeartRate
    @ObservationIgnored @Dependency(\.runningSensor) var runningSensor

    /// The wrist, told of the session in flight (issue #342).
    @ObservationIgnored
    @Dependency(\.watchLive) var watchLive

    /// The register of announced outings, told of this one (issue #529).
    @ObservationIgnored
    @Dependency(\.sessionNotifications) private var sessionNotifications
    @ObservationIgnored @Dependency(\.notifications) private var notifications

    /// When the wrist was last told, and of how much of the route.
    @ObservationIgnored var watchTelling = WatchTelling()

    @ObservationIgnored
    private var pedometerTask: Task<Void, Never>?

    @ObservationIgnored
    private var altimeterTask: Task<Void, Never>?

    @ObservationIgnored private var tickerTask: Task<Void, Never>?

    @ObservationIgnored private var routeTask: Task<Void, Never>?

    @ObservationIgnored private(set) var liveActivity: SessionLiveActivity?
    /// The outing on disk while it runs, and until Santé has it (#1572).
    @ObservationIgnored let journal = OutingJournalWriter()

    /// The steps, the distance and the climb across the pauses: paused
    /// wall-time, and any steps taken while paused, never count.
    @ObservationIgnored private var tally = OutingTally()
    /// A clock that never ran: paused at the instant it began.
    private static let idleTimer = SessionClock(elapsed: 0, at: .distantPast, isPaused: true)

    /// Begin a fresh outing. Does nothing unless the store is idle: `reset()`
    /// brings it back there once the one before is over.
    ///
    /// `activity` is what the finished workout will be stamped with in Santé
    /// (issue #223): the sport the user started (#743). It defaults to
    /// `.walking` like the rest of this path, so a caller that doesn't care
    /// gets the app's historical behaviour.
    /// `minutesBefore` is the day's minutes before the outing (#1311): the
    /// Lock Screen counts down to the goal from there, as the screen does.
    func start(minutesGoal: Int = DailyGoals.Defaults.minutes, minutesBefore: Int = 0, activity: SessionActivity = .walking) {
        guard case .idle = state else { return }
        let session = SessionRecord(startedAt: date.now, activity: activity, bodyMassKg: bodyMassKg)
        timer = SessionClock(elapsed: 0, at: session.startedAt, isPaused: true)
        tally = OutingTally(countsDistanceAlongRoute: activity.sport.descriptor.measuresDistanceAlongRoute)
        route = []
        (pacing, lastFixElapsed) = (OutingPace(), nil)
        beginSegment()
        routeTask = makeRouteTask(for: activity)
        listenToSensors(since: session.startedAt, activity: activity)
        state = .active(session)
        journal.began(session)
        tickerTask = makeTickerTask()
        liveActivity = requestLiveActivity(for: session, minutesGoal: minutesGoal, minutesBefore: minutesBefore)
        tellWatch()
        // A session refused, or not opened in time, is no reason to refuse
        // the outing: it is then saved at the end without one, as before #729.
        sessionOpening = Task { [workoutSession] in
            await self.inTime(Self.saveDeadline, "session iPhone refusée") { try await workoutSession.start(activity, session.startedAt) }
        }
    }

    /// Freeze the clock + pedometer without ending the walk.
    func pause() async {
        guard case .active(var session) = state else { return }
        bankSegment(into: &session)
        cancelObservers()
        state = .paused(session)
        journal.keep(session, isPaused: true)
        tellWatch()
        // Told before the first `await`, so in the order the phases change (#784).
        tellLiveActivity(session: session, isPaused: true)
        announce(.paused)
        if routeTask != nil { await location.setRoutePaused(true) }
        await sessionOpening?.value
        await workoutSession.pause()
    }

    /// Resume after a pause: open a fresh segment and restart the observers.
    func resume() {
        guard case .paused(let session) = state else { return }
        beginSegment()
        state = .active(session)
        journal.keep(session, isPaused: false)
        tickerTask = makeTickerTask()
        tellWatch()
        tellLiveActivity(session: session, isPaused: false)
        announce(.resumed)
        Task {
            if self.routeTask != nil { await self.location.setRoutePaused(false) }
            await self.sessionOpening?.value
            await self.workoutSession.resume()
        }
    }

    /// Stop, cancel observers and persist the workout in HealthKit. Works
    /// from both the active and paused states, once: a call while stopping
    /// does nothing.
    func stop() async {
        let session: SessionRecord
        switch state {
        case .active(var live):
            bankSegment(into: &live)
            live.endedAt = date.now
            session = live
        case .paused(var held):
            held.endedAt = date.now
            session = held
        default:
            return
        }
        // Before the first `await`: a second « Arrêter » finds the session
        // already stopping and leaves (#1003).
        state = .stopping(session)
        cancelObservers()
        routeTask?.cancel()
        stopListeningToSensors()
        let recorded = await settledInTime(session)
        state = .finished(recorded)
        journal.ended(recorded)
        tellWatch()
        // Before the save: the workout it writes wakes the Health observer,
        // which must find the outing already told by the end screen (#529).
        sessionNotifications.recordedHere(recorded.startedAt, recorded.endedAt ?? date.now)
        let saved = await save(recorded)
        await endLiveActivity(takeLiveActivity(), with: session)
        if saved { await landed(recorded) }
        // After the first session (#757), and never awaited: the widgets are
        // reloaded and the watch is answered while the sheet is still up.
        Task { [notifications] in
            _ = await FouleeLog.session.fallback("autorisation des notifications") { try await notifications.requestAuthorization() }
        }
    }

    /// « Réessayer » after a failed save (#1448): the outing is still held
    /// here, so it is written again rather than lost with the screen. Santé
    /// is read first: a save given up on at its deadline may have landed.
    func retrySave() async {
        guard case .finished(let recorded) = state, lastError != nil, !isSaving else { return }
        if await save(recorded, isRetry: true) { await landed(recorded) }
    }

    /// Return to idle so another outing can start.
    func reset() {
        journal.putAway()
        cancelObservers()
        routeTask?.cancel()
        stopListeningToSensors()
        degradedStates = []
        // Normally already ended by stop(), but no path may leak the handle:
        // an unended activity outlives the store on the Lock Screen.
        if let liveActivity = takeLiveActivity() {
            Task { await liveActivity.end(with: nil) }
        }
        timer = Self.idleTimer
        tally = OutingTally()
        route = []
        state = .idle
        lastError = nil
        isSaving = false
        highlight = nil
        tellWatch()
    }

    // MARK: - Segments

    /// Open a fresh live segment starting now and (re)start the pedometer
    /// from that instant so its cumulative counts are segment-relative.
    private func beginSegment() {
        let segmentStart = date.now
        timer.resume(at: segmentStart)
        tally.beginSegment()
        // No steps to count on a ride, and its distance is the route's.
        pedometerTask = tally.countsDistanceAlongRoute ? nil : makePedometerTask(from: segmentStart)
        altimeterTask = makeAltimeterTask()
    }

    /// Stop the clock and fold the live segment's totals into the running
    /// tally: `session` then carries where the outing stands.
    private func bankSegment(into session: inout SessionRecord) {
        let now = date.now
        timer.pause(at: now)
        tally.bank()
        session.elapsed = timer.elapsed(at: now)
        tally.write(to: &session)
    }

    /// The Live Activity's handle, handed over once: no path ends it twice.
    private func takeLiveActivity() -> SessionLiveActivity? {
        defer { liveActivity = nil }
        return liveActivity
    }

    /// Reads the weight in Santé for the calorie estimate (#1030), before
    /// the clock starts.
    func readBodyMass() async {
        bodyMassKg = await healthMetrics.latestBodyMassKg()
    }

    /// Records the outing's counters and announces a kilometre just crossed.
    func noteKilometres(of session: SessionRecord) {
        guard let crossed = pacing.record(session, at: date.now) else { return }
        announce(.kilometre(crossed))
    }

    /// Says `cue` aloud (#1143), behind « Annoncer les kilomètres et les
    /// étapes », in the words the watch uses. The watch never speaks for a
    /// phone session (it is then only a remote): the two never talk over
    /// each other.
    private func announce(_ cue: SessionCue) {
        guard speech.isEnabled() else { return }
        Task { [speech] in await speech.say(cue.spoken()) }
    }

    private func cancelObservers() {
        pedometerTask?.cancel()
        altimeterTask?.cancel()
        tickerTask?.cancel()
        pedometer.closeStream()
    }

    private func makePedometerTask(from start: Date) -> Task<Void, Never> {
        Task { [pedometer] in
            for await sample in pedometer.updates(from: start) {
                guard case .active(var session) = self.state else { continue }
                self.tally.record(steps: sample.steps, distanceMeters: sample.distanceMeters)
                self.tally.write(to: &session)
                session.elapsed = self.timer.elapsed(at: self.date.now)
                self.state = .active(session)
                self.noteKilometres(of: session)
                self.liveActivity?.noteChange()
            }
        }
    }

    /// `nil` for a sport without a route (#745): no GPS, and no location
    /// permission asked for or missed.
    private func makeRouteTask(for activity: SessionActivity) -> Task<Void, Never>? {
        guard activity.sport.descriptor.tracksRoute else { return nil }
        // Build the stream now, then drain it in a task that, like this
        // store, runs on the main actor.
        let updates = location.routeUpdates()
        let locationAccess = location.access
        let motionAccess = motionActivity.access
        return Task {
            self.degradedStates = DegradedState.permissions(location: await locationAccess(), motion: motionAccess())
            for await fix in updates {
                // A pause is not part of the route: where the phone went
                // meanwhile is neither drawn nor counted.
                guard case .active = self.state else { continue }
                self.route.append(fix.coordinate)
                self.journal.fix(fix)
                // Set only when it moves: each write redraws the screen.
                if case .active(let session) = self.state, self.lastFixElapsed != session.elapsed {
                    self.lastFixElapsed = session.elapsed
                }
                self.countAlongRoute(to: fix.coordinate)
            }
        }
    }

    /// The single error boundary: a failure is kept as `lastError`, cleared
    /// by the next attempt.
    private func runOrTrap(_ step: FailureNotice.Step, isOuting: Bool, _ body: () async throws -> Void) async -> Bool {
        lastError = nil
        do {
            try await body()
            return true
        } catch {
            lastError = FailureNotice(step, error: error, isOuting: isOuting)
            return false
        }
    }
}

// MARK: - Saving and recovery

extension ActiveSessionStore {
    /// The session's builder saves the outing; without a session, the outing
    /// is saved here (#729). A failed session is dropped, so a retry finds
    /// none and saves here. `true` once Santé has the outing; a save that does
    /// not answer in time fails like one refused, and leaves « Réessayer ».
    private func save(_ recorded: SessionRecord, isRetry: Bool = false) async -> Bool {
        isSaving = true
        defer { isSaving = false }
        if isRetry {
            // Not written blind: a Santé that cannot be read leaves « Réessayer ».
            guard let isSaved = await isInSante(recorded) else { return false }
            if isSaved {
                lastError = nil
                return true
            }
        }
        let opening = sessionOpening.take() // before the wait: a new outing has its own
        let route = await journal.route(of: recorded)
        if await savedBySession(recorded, route: route, after: opening) { return true }
        return await runOrTrap(.save, isOuting: recorded.activity.sport.descriptor.isOuting) {
            try await bounded(Self.saveDeadline) { [healthWorkouts] in try await healthWorkouts.saveWorkout(recorded, route) }
        }
    }

    /// The outing is in Santé: the widgets and its best follow.
    private func landed(_ recorded: SessionRecord) async {
        journal.saved(recorded)
        // Today's walk just landed in HealthKit — push the streak +
        // exercise-minute widgets to refresh right away rather than
        // waiting for the next tick; the water widget has nothing new (#787).
        for kind in WidgetKind.activity { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
        let workouts = await inTime(Self.sideDeadline, "relecture") { [healthWorkouts] in
            try await healthWorkouts.recentWorkouts(SessionNotifier.daysBack)
        }
        if let workouts {
            let end = recorded.endedAt ?? date.now
            highlight = SessionHighlight.ofOuting(from: recorded.startedAt, to: end, among: workouts)
        }
    }

    /// Take back an outing whose session iOS kept running while the app was
    /// gone (#729), instead of the second outing the user would start.
    ///
    /// The steps since the start are read back from the pedometer; the route,
    /// the distance and the climb come from the journal written before the
    /// app was killed (#1572), and go on from there. `false` when an outing
    /// started meanwhile: it keeps the store (#1709).
    func adopt(_ recovered: RecoveredPhoneWorkout, minutesGoal: Int) async -> Bool {
        let (steps, start, now) = (pedometer.steps, recovered.startedAt, date.now)
        let counted = await inTime(Self.sideDeadline, "pas depuis le départ") { await steps(start, now) }
        guard case .idle = state else { return false }
        var session: SessionRecord
        (session, route) = journal.takenBack(SessionRecord(startedAt: recovered.startedAt, activity: recovered.activity))
        let stepsSoFar = counted.flatMap(\.self) ?? session.steps
        timer = SessionClock(elapsed: recovered.elapsed, at: date.now, isPaused: true)
        tally = OutingTally(
            countsDistanceAlongRoute: recovered.activity.sport.descriptor.measuresDistanceAlongRoute,
            steps: stepsSoFar,
            distanceMeters: session.distanceMeters,
            elevation: Elevation(ascent: session.elevationGainMeters, descent: session.elevationLossMeters)
        )
        session.elapsed = recovered.elapsed
        session.steps = stepsSoFar
        pacing.forgetKilometres()
        routeTask = makeRouteTask(for: recovered.activity)
        listenToSensors(since: recovered.startedAt, activity: recovered.activity)
        if recovered.isPaused {
            state = .paused(session)
            if routeTask != nil { await location.setRoutePaused(true) }
        } else {
            state = .active(session)
            beginSegment()
            tickerTask = makeTickerTask()
        }
        // Once the state is set: the Lock Screen is told the sport and the
        // time already elapsed.
        journal.keep(session, isPaused: recovered.isPaused)
        liveActivity = resumedLiveActivity(for: session, isPaused: recovered.isPaused, minutesGoal: minutesGoal)
        tellWatch()
        return true
    }
}

extension ActiveSessionStore {
    fileprivate func makeAltimeterTask() -> Task<Void, Never> {
        Task { [altitude] in
            for await elevation in altitude.updates() {
                // The altimeter repeats itself on the flat (#1479).
                guard case .active(var session) = self.state, self.tally.record(elevation) else { continue }
                self.tally.write(to: &session)
                self.state = .active(session)
            }
        }
    }

    // The screen draws its clock from `clockBasis` (#1479) and the Live
    // Activity runs its own system timer; this tick sends the latter the
    // figures that moved, every ten seconds at most (#784), and redraws the
    // screen only as often as what the elapsed time decides moves.
    fileprivate func makeTickerTask() -> Task<Void, Never> {
        Task { [clock] in
            while !Task.isCancelled {
                try? await clock.sleep(for: .seconds(1))
                guard case .active(var session) = self.state else { continue }
                let shown = session.elapsed
                session.elapsed = self.timer.elapsed(at: self.date.now)
                if Self.redraws(from: shown, to: session.elapsed) { self.state = .active(session) }
                self.journal.keepIfDue(session)
                self.tellLiveActivityIfDue(session: session)
                await self.tellWatchIfDue()
            }
        }
    }

    /// Adds the step to `coordinate` to a ride's distance (#750), while the
    /// outing is under way.
    fileprivate func countAlongRoute(to coordinate: Coordinate) {
        guard case .active(var session) = state, tally.record(coordinate) else { return }
        tally.write(to: &session)
        state = .active(session)
        noteKilometres(of: session)
        liveActivity?.noteChange()
    }
}
