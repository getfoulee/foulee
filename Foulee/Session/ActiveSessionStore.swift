import Dependencies
import FouleeHealth
import FouleeDomain
import FouleeLiveActivityModel
import Foundation
import Observation
import WidgetKit

/// Owns the in-flight walk: starts/stops the pedometer stream, ticks the
/// elapsed timer once a second, saves a `HKWorkout` on stop. Supports
/// pausing — the clock and pedometer freeze and paused time never counts.
///
/// State is a simple four-case enum so the view binds against it
/// declaratively (no flag soup). Errors funnel through a single
/// `runOrTrap` boundary; the rest of the file is happy-path.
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

    /// Fixes recorded since the walk started, drawn by the route map. Keeps
    /// recording across pauses — a pause just leaves a straight gap.
    private(set) var route: [Coordinate] = []
    /// When the clock would have read 0:00, while it runs (#1479): the screen
    /// draws the duration from it every second, so the store need not.
    /// `nil` while paused or over.
    private(set) var clockBasis: Date?
    /// Read before the clock starts, for the calorie estimate (#1030).
    var bodyMassKg: Double?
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
    @ObservationIgnored @Dependency(\.healthMetrics) var healthMetrics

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

    /// The announcements' voice and kilometres (#1143); none for an outing picked up after a relaunch.
    @ObservationIgnored @Dependency(\.speech) var speech
    @ObservationIgnored var splitRecorder: SplitRecorder?
    /// The live pace (#1211), over the last few hundred metres; `nil` before.
    @ObservationIgnored var paceEstimator = PaceEstimator()
    var recentPace: TimeInterval?
    /// The outing's elapsed time at its latest GPS fix (#1311), `nil` before
    /// the first: what tells « GPS faible » from a pace not known yet.
    var lastFixElapsed: TimeInterval?

    /// The wrist, told of the session in flight (issue #342).
    @ObservationIgnored
    @Dependency(\.watchLive) var watchLive

    /// The register of announced outings, told of this one (issue #529).
    @ObservationIgnored
    @Dependency(\.sessionNotifications) private var sessionNotifications
    @ObservationIgnored @Dependency(\.notifications) private var notifications

    /// When the wrist was last told; paces `tellWatchIfDue`.
    @ObservationIgnored var lastWatchUpdateAt: Date?

    @ObservationIgnored
    private var pedometerTask: Task<Void, Never>?

    @ObservationIgnored
    private var altimeterTask: Task<Void, Never>?

    @ObservationIgnored private var tickerTask: Task<Void, Never>?

    @ObservationIgnored private var routeTask: Task<Void, Never>?

    @ObservationIgnored var liveActivity: SessionLiveActivity?
    /// The outing on disk while it runs, and until Santé has it (#1572).
    @ObservationIgnored let journal = OutingJournalWriter()

    // A pause splits the walk into segments. `banked*` carries the totals
    // from finished segments; the live segment (started at `segmentStart`,
    // counting `segment*`) is added on top. Paused wall-time — and any
    // steps taken while paused — never make it into the banked totals.
    @ObservationIgnored private var bankedElapsed: TimeInterval = 0
    @ObservationIgnored private var bankedSteps = 0
    @ObservationIgnored private var bankedDistance: Double = 0
    @ObservationIgnored private var bankedElevation = Elevation.zero
    @ObservationIgnored private var segmentStart = Date.distantPast
    @ObservationIgnored private var segmentSteps = 0
    @ObservationIgnored private var segmentDistance: Double = 0
    @ObservationIgnored private var segmentElevation = Elevation.zero
    /// A ride's distance is summed along the route rather than read from the
    /// pedometer (#750), from the last fix of the live segment.
    @ObservationIgnored private var countsDistanceAlongRoute = false
    @ObservationIgnored private var lastDistanceFix: Coordinate?

    /// Begin a fresh session. No-op when already active or finished — call
    /// `reset()` first to start a second walk in the same screen lifetime.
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
        bankedElapsed = 0
        bankedSteps = 0
        bankedDistance = 0
        bankedElevation = .zero
        route = []
        splitRecorder = SplitRecorder()
        (paceEstimator, recentPace, lastFixElapsed) = (PaceEstimator(), nil, nil)
        countsDistanceAlongRoute = activity.sport.descriptor.measuresDistanceAlongRoute
        beginSegment()
        routeTask = makeRouteTask(for: activity)
        state = .active(session)
        journal.began(session)
        tickerTask = makeTickerTask()
        startLiveActivity(for: session, minutesGoal: minutesGoal, minutesBefore: minutesBefore)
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
        bankSegment()
        cancelObservers()
        session.elapsed = bankedElapsed
        session.steps = bankedSteps
        session.distanceMeters = bankedDistance
        session.elevationGainMeters = bankedElevation.ascent
        session.elevationLossMeters = bankedElevation.descent
        state = .paused(session)
        journal.keep(session, isPaused: true)
        clockBasis = nil
        tellWatch()
        // Told before the first `await`, so in the order the phases change (#784).
        tellLiveActivity(session: session, isPaused: true)
        announce(SpokenCue.paused())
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
        announce(SpokenCue.resumed())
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
            bankSegment()
            live.elapsed = bankedElapsed
            live.steps = bankedSteps
            live.distanceMeters = bankedDistance
            live.elevationGainMeters = bankedElevation.ascent
            live.elevationLossMeters = bankedElevation.descent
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
        clockBasis = nil
        cancelObservers()
        routeTask?.cancel()
        let recorded = await settledInTime(session)
        state = .finished(recorded)
        journal.ended(recorded)
        tellWatch()
        // Before the save: the workout it writes wakes the Health observer,
        // which must find the outing already told by the end screen (#529).
        sessionNotifications.recordedHere(recorded.startedAt, recorded.endedAt ?? date.now)
        let saved = await save(recorded)
        await endLiveActivity(with: session)
        if saved { await landed(recorded) }
        // After the first session (#757), and never awaited: the widgets are
        // reloaded and the watch is answered while the sheet is still up.
        Task { [notifications] in
            _ = await FouleeLog.session.fallback("autorisation des notifications") { try await notifications.requestAuthorization() }
        }
    }

    /// « Réessayer » after a failed save (#1448): the outing is still held
    /// here, so it is written again rather than lost with the screen.
    func retrySave() async {
        guard case .finished(let recorded) = state, lastError != nil, !isSaving else { return }
        if await save(recorded) { await landed(recorded) }
    }

    /// Return to idle so a second walk can be started in the same screen.
    func reset() {
        journal.putAway()
        cancelObservers()
        routeTask?.cancel()
        degradedStates = []
        // Normally already ended by stop(), but no path may leak the handle:
        // an unended activity outlives the store on the Lock Screen.
        if let liveActivity {
            self.liveActivity = nil
            Task { await liveActivity.end(with: nil) }
        }
        bankedElapsed = 0
        bankedSteps = 0
        bankedDistance = 0
        bankedElevation = .zero
        segmentSteps = 0
        segmentDistance = 0
        segmentElevation = .zero
        route = []
        clockBasis = nil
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
        segmentStart = date.now
        clockBasis = segmentStart.addingTimeInterval(-bankedElapsed)
        segmentSteps = 0
        segmentDistance = 0
        segmentElevation = .zero
        // A pause is not ridden: the distance resumes from the next fix.
        lastDistanceFix = nil
        // No steps to count on a ride, and its distance is the route's.
        pedometerTask = countsDistanceAlongRoute ? nil : makePedometerTask(from: segmentStart)
        altimeterTask = makeAltimeterTask()
    }

    /// Fold the live segment's totals into the running tally.
    private func bankSegment() {
        bankedElapsed += date.now.timeIntervalSince(segmentStart)
        bankedSteps += segmentSteps
        bankedDistance += segmentDistance
        bankedElevation += segmentElevation
        segmentSteps = 0
        segmentDistance = 0
        segmentElevation = .zero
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
                self.segmentSteps = sample.steps
                self.segmentDistance = sample.distanceMeters
                session.steps = self.bankedSteps + sample.steps
                session.distanceMeters = self.bankedDistance + sample.distanceMeters
                session.elapsed = self.bankedElapsed + self.date.now.timeIntervalSince(self.segmentStart)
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
            for await coordinate in updates {
                // A pause is not part of the route: where the phone went
                // meanwhile is neither drawn nor counted.
                guard case .active = self.state else { continue }
                self.route.append(coordinate)
                self.journal.fix(coordinate)
                // Set only when it moves: each write redraws the screen.
                if case .active(let session) = self.state, self.lastFixElapsed != session.elapsed {
                    self.lastFixElapsed = session.elapsed
                }
                self.countAlongRoute(to: coordinate)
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
    private func save(_ recorded: SessionRecord) async -> Bool {
        isSaving = true
        defer { isSaving = false }
        let opening = sessionOpening
        sessionOpening = nil
        if await savedBySession(recorded, after: opening) { return true }
        return await runOrTrap(.save, isOuting: recorded.activity.sport.descriptor.isOuting) {
            try await bounded(Self.saveDeadline) { [healthWorkouts] in try await healthWorkouts.saveWorkout(recorded) }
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
    /// app was killed (#1572), and go on from there.
    func adopt(_ recovered: RecoveredPhoneWorkout, minutesGoal: Int) async {
        guard case .idle = state else { return }
        var session: SessionRecord
        (session, route) = journal.takenBack(SessionRecord(startedAt: recovered.startedAt, activity: recovered.activity))
        bankedElapsed = recovered.elapsed
        bankedSteps = await pedometer.steps(recovered.startedAt, date.now) ?? session.steps
        bankedDistance = session.distanceMeters
        bankedElevation = Elevation(ascent: session.elevationGainMeters, descent: session.elevationLossMeters)
        session.elapsed = bankedElapsed
        session.steps = bankedSteps
        splitRecorder = nil
        countsDistanceAlongRoute = recovered.activity.sport.descriptor.measuresDistanceAlongRoute
        routeTask = makeRouteTask(for: recovered.activity)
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
        resumeLiveActivity(for: session, isPaused: recovered.isPaused, minutesGoal: minutesGoal)
        tellWatch()
    }
}

extension ActiveSessionStore {
    fileprivate func makeAltimeterTask() -> Task<Void, Never> {
        Task { [altitude] in
            for await elevation in altitude.updates() {
                // The altimeter repeats itself on the flat (#1479).
                guard case .active(var session) = self.state, elevation != self.segmentElevation else { continue }
                self.segmentElevation = elevation
                let total = self.bankedElevation + elevation
                session.elevationGainMeters = total.ascent
                session.elevationLossMeters = total.descent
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
                session.elapsed = self.bankedElapsed + self.date.now.timeIntervalSince(self.segmentStart)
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
        guard countsDistanceAlongRoute, case .active(var session) = state else { return }
        segmentDistance += RouteDistance.step(from: lastDistanceFix, to: coordinate)
        lastDistanceFix = coordinate
        session.distanceMeters = bankedDistance + segmentDistance
        state = .active(session)
        noteKilometres(of: session)
        liveActivity?.noteChange()
    }
}

extension ActiveSessionStore {
    /// How often the tick redraws the screen (#1479): the goal's minutes,
    /// « GPS faible » and the end of « Annuler » need no finer.
    static let redrawStep: TimeInterval = 5

    /// Whether the elapsed time moved enough, from `shown` to `elapsed`, to
    /// redraw: a new step, or the end of the window to cancel.
    static func redraws(from shown: TimeInterval, to elapsed: TimeInterval) -> Bool {
        Int(shown / redrawStep) != Int(elapsed / redrawStep) || (shown < cancelWindow) != (elapsed < cancelWindow)
    }
}
