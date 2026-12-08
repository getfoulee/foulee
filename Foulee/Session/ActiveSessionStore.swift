@preconcurrency import ActivityKit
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
        case finished(SessionRecord)
    }

    private(set) var state: State = .idle
    private(set) var lastError: String?
    /// What the finished outing has best, once Santé has it (issue #531).
    private(set) var highlight: SessionHighlight?

    /// Fixes recorded since the walk started, drawn by the route map. Keeps
    /// recording across pauses — a pause just leaves a straight gap.
    private(set) var route: [Coordinate] = []
    /// What this outing goes without — a route, live steps — because iOS
    /// refused it (issue #611). Read once, when it starts.
    private(set) var degradedStates: [DegradedState] = []

    @ObservationIgnored
    @Dependency(\.pedometer) var pedometer

    @ObservationIgnored
    @Dependency(\.altitude) private var altitude

    @ObservationIgnored
    @Dependency(\.location) private var location

    @ObservationIgnored
    @Dependency(\.healthKit) private var healthKit

    /// The outing's `HKWorkoutSession` (#729), when HealthKit grants one.
    @ObservationIgnored
    @Dependency(\.phoneWorkoutSession) private var workoutSession

    /// The session's opening, awaited before anything else asks it to act.
    @ObservationIgnored private var sessionOpening: Task<Void, Never>?

    /// The session's own motion history, read once at `stop()` (issue #246).
    @ObservationIgnored
    @Dependency(\.motionActivity) var motionActivity

    @ObservationIgnored
    @Dependency(\.continuousClock) private var clock

    @ObservationIgnored
    @Dependency(\.date) var date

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

    @ObservationIgnored
    private var tickerTask: Task<Void, Never>?

    @ObservationIgnored
    private var routeTask: Task<Void, Never>?

    @ObservationIgnored
    private var liveActivity: Activity<SessionActivityAttributes>?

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
    func start(minutesGoal: Int = 20, activity: SessionActivity = .walking) {
        guard case .idle = state else { return }
        let session = SessionRecord(startedAt: date.now, activity: activity)
        bankedElapsed = 0
        bankedSteps = 0
        bankedDistance = 0
        bankedElevation = .zero
        route = []
        countsDistanceAlongRoute = activity.sport.descriptor.measuresDistanceAlongRoute
        beginSegment()
        routeTask = makeRouteTask(for: activity)
        state = .active(session)
        tickerTask = makeTickerTask()
        startLiveActivity(minutesGoal: minutesGoal)
        tellWatch()
        // A refused session is no reason to refuse the outing: it is then
        // saved at the end without one, as before #729.
        sessionOpening = Task { [workoutSession] in
            try? await workoutSession.start(activity, session.startedAt)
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
        tellWatch()
        await sessionOpening?.value
        await workoutSession.pause()
        await pushLiveActivity(session: session, isPaused: true)
    }

    /// Resume after a pause: open a fresh segment and restart the observers.
    func resume() {
        guard case .paused(let session) = state else { return }
        beginSegment()
        state = .active(session)
        tickerTask = makeTickerTask()
        tellWatch()
        Task {
            await self.sessionOpening?.value
            await self.workoutSession.resume()
            await self.pushLiveActivity(session: session, isPaused: false)
        }
    }

    /// Stop, cancel observers and persist the workout in HealthKit. Works
    /// from both the active and paused states.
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
        cancelObservers()
        routeTask?.cancel()
        let recorded = await settled(session)
        state = .finished(recorded)
        tellWatch()
        // Before the save: the workout it writes wakes the Health observer,
        // which must find the outing already told by the end screen (#529).
        sessionNotifications.recordedHere(recorded.startedAt, recorded.endedAt ?? date.now)
        await save(recorded)
        await endLiveActivity(with: session)
        _ = try? await notifications.requestAuthorization() // after the first session (#757)

        // Today's walk just landed in HealthKit — push the streak +
        // exercise-minute widgets to refresh right away rather than
        // waiting for the next 1 h tick.
        WidgetCenter.shared.reloadAllTimelines()
        // Read back from Santé: an outing that failed to save shows none.
        if let workouts = try? await healthKit.recentWorkouts(SessionNotifier.daysBack) {
            let end = recorded.endedAt ?? date.now
            highlight = SessionHighlight.ofOuting(from: recorded.startedAt, to: end, among: workouts)
        }
    }

    /// Return to idle so a second walk can be started in the same screen.
    func reset() {
        cancelObservers()
        routeTask?.cancel()
        degradedStates = []
        // Normally already ended by stop(), but no path may leak the handle:
        // an unended activity outlives the store on the Lock Screen.
        if let liveActivity {
            self.liveActivity = nil
            Task { await liveActivity.end(nil, dismissalPolicy: .immediate) }
        }
        bankedElapsed = 0
        bankedSteps = 0
        bankedDistance = 0
        bankedElevation = .zero
        segmentSteps = 0
        segmentDistance = 0
        segmentElevation = .zero
        route = []
        state = .idle
        lastError = nil
        highlight = nil
        tellWatch()
    }

    // MARK: - Segments

    /// Open a fresh live segment starting now and (re)start the pedometer
    /// from that instant so its cumulative counts are segment-relative.
    private func beginSegment() {
        segmentStart = date.now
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
                await MainActor.run {
                    guard case .active(var session) = self.state else { return }
                    self.segmentSteps = sample.steps
                    self.segmentDistance = sample.distanceMeters
                    session.steps = self.bankedSteps + sample.steps
                    session.distanceMeters = self.bankedDistance + sample.distanceMeters
                    session.elapsed = self.bankedElapsed
                        + self.date.now.timeIntervalSince(self.segmentStart)
                    self.state = .active(session)
                    Task { await self.pushLiveActivity(session: session, isPaused: false) }
                }
            }
        }
    }

    private func makeAltimeterTask() -> Task<Void, Never> {
        Task { [altitude] in
            for await elevation in altitude.updates() {
                await MainActor.run {
                    guard case .active(var session) = self.state else { return }
                    self.segmentElevation = elevation
                    let total = self.bankedElevation + elevation
                    session.elevationGainMeters = total.ascent
                    session.elevationLossMeters = total.descent
                    self.state = .active(session)
                }
            }
        }
    }

    /// `nil` for a sport without a route (#745): no GPS, and no location
    /// permission asked for or missed.
    private func makeRouteTask(for activity: SessionActivity) -> Task<Void, Never>? {
        guard activity.sport.descriptor.tracksRoute else { return nil }
        // Build the stream on the main actor (we're @MainActor here), then
        // drain it off the hot path, appending each fix back on the main actor.
        let updates = location.routeUpdates()
        let (requestLocation, locationAccess) = (location.requestWhenInUse, location.access)
        let motionAccess = motionActivity.access
        return Task {
            _ = await requestLocation() // at the first outing with a route (#757)
            let missing = DegradedState.permissions(location: await locationAccess(), motion: motionAccess())
            await MainActor.run { self.degradedStates = missing }
            for await coordinate in updates {
                await MainActor.run {
                    self.route.append(coordinate)
                    self.countAlongRoute(to: coordinate)
                }
            }
        }
    }

    // Drives the in-app clock only — the Live Activity runs its own
    // system timer and is updated on events, not on this tick.
    private func makeTickerTask() -> Task<Void, Never> {
        Task { [clock] in
            while !Task.isCancelled {
                try? await clock.sleep(for: .seconds(1))
                await MainActor.run {
                    guard case .active(var session) = self.state else { return }
                    session.elapsed = self.bankedElapsed
                        + self.date.now.timeIntervalSince(self.segmentStart)
                    self.state = .active(session)
                    self.tellWatchIfDue()
                }
            }
        }
    }

    private func runOrTrap<T: Sendable>(_ body: () async throws -> T) async -> T? {
        do {
            return try await body()
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }
}

// MARK: - Saving and recovery

extension ActiveSessionStore {
    /// The session's builder saves the outing; without a session, the outing
    /// is saved here (#729).
    private func save(_ recorded: SessionRecord) async {
        await sessionOpening?.value
        sessionOpening = nil
        let savedBySession = (try? await workoutSession.finish(recorded)) ?? false
        if !savedBySession {
            await runOrTrap { try await healthKit.saveWorkout(recorded) }
        }
    }

    /// Take back an outing whose session iOS kept running while the app was
    /// gone (#729), instead of the second outing the user would start.
    ///
    /// The steps since the start are read back from the pedometer; the route,
    /// the distance and the climb measured before the app was killed are lost
    /// with it, and start again from here.
    func adopt(_ recovered: RecoveredPhoneWorkout, minutesGoal: Int) async {
        guard case .idle = state else { return }
        var session = SessionRecord(startedAt: recovered.startedAt, activity: recovered.activity)
        bankedElapsed = recovered.elapsed
        bankedSteps = await pedometer.steps(recovered.startedAt, date.now) ?? 0
        session.elapsed = bankedElapsed
        session.steps = bankedSteps
        route = []
        countsDistanceAlongRoute = recovered.activity.sport.descriptor.measuresDistanceAlongRoute
        routeTask = makeRouteTask(for: recovered.activity)
        startLiveActivity(minutesGoal: minutesGoal)
        if recovered.isPaused {
            state = .paused(session)
        } else {
            state = .active(session)
            beginSegment()
            tickerTask = makeTickerTask()
        }
        tellWatch()
    }
}

// MARK: - Live Activity

private extension ActiveSessionStore {
    func startLiveActivity(minutesGoal: Int) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        // A crash/force-quit mid-walk can leave a stray activity behind; end
        // it before requesting so the Lock Screen never shows two walks. Also
        // the second of the two places that clear an activity left in flight
        // by a previous *build* — see `WalkActivityAttributes.init(from:)` for
        // why that enumeration is only reachable while the attributes still
        // decode last version's payload.
        for stray in Activity<SessionActivityAttributes>.activities {
            Task { await stray.end(nil, dismissalPolicy: .immediate) }
        }
        for stray in Activity<WalkActivityAttributes>.activities {
            Task { await stray.end(nil, dismissalPolicy: .immediate) }
        }
        let attributes = liveActivityAttributes(minutesGoal: minutesGoal)
        let state = SessionActivityState(
            timerBasis: date.now,
            pausedAt: nil,
            elapsed: 0,
            steps: 0,
            distanceKm: 0,
            activeCalories: 0
        )
        let content = ActivityContent(state: state, staleDate: nextStaleDate())
        // The failure stays non-fatal — a walk that cannot draw a Live Activity
        // is still a walk, and always was. What changes is that it stops being
        // *invisible* (issue #273): `try?` reported "Live Activities are off in
        // Réglages" and "ActivityKit refused a background request" as the same
        // nil. Issue #275 has to tell those two apart on a real wrist, with no
        // debugger attached, so the reason has to reach the console.
        do {
            liveActivity = try Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
        } catch {
            FouleeLog.liveActivity.error(
                "Activity.request a échoué : \(error.localizedDescription, privacy: .public)"
            )
        }
    }

    func pushLiveActivity(session: SessionRecord, isPaused: Bool) async {
        guard let liveActivity else { return }
        await liveActivity.update(
            ActivityContent(
                state: activityState(for: session, isPaused: isPaused),
                staleDate: nextStaleDate()
            )
        )
    }

    func endLiveActivity(with session: SessionRecord) async {
        guard let liveActivity else { return }
        await liveActivity.end(
            ActivityContent(
                state: activityState(for: session, isPaused: true),
                staleDate: nil
            ),
            dismissalPolicy: .immediate
        )
        self.liveActivity = nil
    }

    func activityState(
        for session: SessionRecord,
        isPaused: Bool
    ) -> SessionActivityState {
        let now = date.now
        return SessionActivityState(
            timerBasis: now.addingTimeInterval(-session.elapsed),
            pausedAt: isPaused ? now : nil,
            elapsed: session.elapsed,
            steps: session.steps,
            distanceKm: session.distanceKm,
            activeCalories: session.estimatedCalories,
            climbMeters: session.elevationGainMeters,
            descentMeters: session.elevationLossMeters
        )
    }

    // Counters only move on event pushes; past this the system greys the
    // content out as stale (the clock keeps ticking regardless).
    func nextStaleDate() -> Date {
        date.now.addingTimeInterval(10 * 60)
    }
}

extension ActiveSessionStore {
    /// Adds the step to `coordinate` to a ride's distance (#750), while the
    /// outing is under way.
    fileprivate func countAlongRoute(to coordinate: Coordinate) {
        guard countsDistanceAlongRoute, case .active(var session) = state else { return }
        segmentDistance += RouteDistance.step(from: lastDistanceFix, to: coordinate)
        lastDistanceFix = coordinate
        session.distanceMeters = bankedDistance + segmentDistance
        state = .active(session)
        Task { await pushLiveActivity(session: session, isPaused: false) }
    }
}
