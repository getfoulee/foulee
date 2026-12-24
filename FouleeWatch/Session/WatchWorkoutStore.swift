import Dependencies
import FouleeDomain
import FouleeHealth
@preconcurrency import HealthKit
import Observation
import SwiftUI
import WatchKit
import WidgetKit

/// Drives the live walking workout on watchOS via `HKWorkoutSession` +
/// `HKLiveWorkoutBuilder` — the same APIs the Workouts app uses, which
/// gives us real heart-rate, distance and calorie samples instead of the
/// CMPedometer estimates the iPhone target relies on. The HealthKit calls
/// go through `WorkoutEngine`, shared with the iPhone (#730).
///
/// State is a tiny three-case enum so the view binds declaratively. Errors
/// funnel through a single boundary (`runOrTrap`); the rest is happy-path.
@Observable
final class WatchWorkoutStore: NSObject {
    enum State: Equatable {
        case idle
        case active(WatchWorkoutMetrics)
        /// `saveFailed` travels with the summary: `endCollection`/
        /// `finishWorkout` can throw after a perfectly good walk, and the
        /// summary screen is the only place the user can still act on it.
        case ended(WatchWorkoutMetrics, saveFailed: Bool)
    }

    private(set) var state: State = .idle
    private(set) var lastError: FailureNotice?
    /// From the tap on « Arrêter » until Santé answers: the summary says so,
    /// and a second tap is ignored (issues #380, #1325).
    private(set) var isSaving = false
    /// « Annuler la séance » under way (#1047), told apart from a save so the
    /// screen says « Annulation… » (#1324). Set in its own file.
    var isDiscarding = false
    /// From the tap on « Réessayer » until Santé answers (#1324): one try at
    /// a time, and the button says so.
    private(set) var isRetrying = false
    /// From launch until a session left running is picked up, or found absent
    /// (issue #554): a second launch signal joins it, and a start waits for it.
    @ObservationIgnored var recovery: Task<Void, Never>?

    /// Internal for `WatchWorkoutStore+Recovery` (issue #554).
    @ObservationIgnored let engine: WorkoutEngine
    /// The legs of an outing Santé already holds (issue #554).
    @ObservationIgnored let savedLegs: @MainActor (_ outingID: UUID) async -> [WatchWorkoutSegment]
    /// The time every pause, leg and batch is dated with, injected as on the
    /// iPhone (#723) so tests drive it instead of racing the runner's clock
    /// (issue #406): a pause test once failed because a slow machine took over
    /// a second to start a session.
    @ObservationIgnored @Dependency(\.date) var date
    /// How a call to the system is given up on (issue #972): a wait of the
    /// given length, which a test returns at once or never.
    @ObservationIgnored let deadline: @Sendable (Duration) async -> Void
    /// Internal, not private, because `WatchWorkoutStore+Legs` answers « is
    /// this callback about the leg in flight? » from it (issue #290) — and that
    /// question belongs next to the delegates that ask it, not here.
    @ObservationIgnored var sessionHandle: WorkoutSessionHandle?
    /// What the outing's end left to write on its last leg (#1575).
    @ObservationIgnored var closing: OutingClosing?
    /// The mirror offered beside the session, never before it (#912).
    @ObservationIgnored var mirrorOffer: Task<Void, Never>?
    /// The change of sport under way, which `stop()` lets end first (#1007).
    @ObservationIgnored var legChange: Task<Void, Never>?
    /// The legs a change of sport ended without saving them (#1576).
    @ObservationIgnored var unsavedLegs: [UnsavedLeg] = []
    /// A start under way, still asking Santé (#1073). Observed: « Démarrer »
    /// says « Démarrage… » and the sport picker stays until it ends (#1322).
    var isStarting = false
    /// Told once an outing is in Santé: « Statistique » on the watch face
    /// reads the day again, which the outing just moved.
    @ObservationIgnored var outingSaved: () -> Void = {
        WidgetCenter.shared.reloadTimelines(ofKind: WatchComplicationKind.stat)
    }
    /// Where a start is remembered; a test keeps it off the App Group.
    @ObservationIgnored var recordsStart: (SessionActivity, Date) -> Void = { LastSportRecord.record(of: $0, at: $1) }
    @ObservationIgnored let detection: WatchActivityDetection
    /// What detection says is happening right now — the source of the sport
    /// named on screen (issue #250).
    @ObservationIgnored var currentActivity: SessionActivity = .walking
    /// The legs of this outing that are already saved as their own `HKWorkout`
    /// (issue #265).
    ///
    /// A change of sport ends the running leg and opens another — the way Forme
    /// does it, and the only way Santé ends up with a walk *and* a run.
    /// HealthKit refuses to segment a single session (#256).
    @ObservationIgnored var finishedLegs: [WatchWorkoutSegment] = []
    /// When the leg in flight began. Its own builder counts from here.
    @ObservationIgnored var legStartedAt: Date {
        didSet { strength.legStartedAt = legStartedAt }
    }
    /// The sport the leg in flight is **recorded** as: the display follows
    /// detection at once, the recording waits (see `applySwitch`).
    @ObservationIgnored var legActivity: SessionActivity = .walking
    /// Tells the leg in flight from the finished ones in one list.
    @ObservationIgnored var legIdentity = UUID()
    /// Ties every leg of this outing together in Santé (issue #316).
    @ObservationIgnored var outingID = UUID()
    /// What the leg in flight has measured so far, as of the last batch.
    @ObservationIgnored var currentLeg = WatchActivityTotals.zero
    /// The average heart rate of the leg in flight (#1022).
    @ObservationIgnored var currentLegHeartRate: Double?
    /// The live heart-rate zone and the builder that stated it (#1057).
    @ObservationIgnored var liveZone: LiveHeartRateZone?
    /// The curve's last three minutes (#1178), kept across legs, and the
    /// sensor's last reading, shown until it is too old to be the wearer's.
    @ObservationIgnored var heartRateTrace = HeartRateTrace()
    @ObservationIgnored var lastHeartRate: HeartRateReading?
    /// A confirmed change waiting to become a leg (#265), dated from the
    /// boundary, timed from the decision (#331).
    @ObservationIgnored var pendingSplit: ActivitySwitchDetector.Switch?
    /// « Garder » (#1329): no change of sport until the end of the outing.
    @ObservationIgnored var keepsSport = false
    /// Paused time of the leg in flight, and the pause under way (#384).
    @ObservationIgnored var legPausedDuration: TimeInterval = 0
    @ObservationIgnored var pausedSince: Date?
    /// Pauses a ride at a stop (#843); nil for any other sport, or with the
    /// switch off on the iPhone.
    @ObservationIgnored var autoPause: AutoPauseRule?
    /// A triathlon's stage and when it began (#754); nil for any other sport.
    @ObservationIgnored var triathlon: TriathlonProgress?
    /// A strength session's sets, and where its rest and exercises are kept (#876, #878).
    @ObservationIgnored let strength: WatchStrengthSession
    /// The interval plan under way (#880); nil without one.
    @ObservationIgnored var intervals: IntervalRun?
    /// Whether the iPhone's switch lets a ride pause itself, read as each
    /// outing starts.
    @ObservationIgnored var pausesRidesAtStops: () -> Bool = { WatchSyncStore.read()?.pausesRidesAtStops ?? true }
    /// When the next snapshot goes to the phone (issues #278, #1480).
    @ObservationIgnored var mirrorSchedule = MirrorSendSchedule()
    /// The wearer's recent speed, smoothed (issue #300).
    @ObservationIgnored var paceEstimator = PaceEstimator()
    /// The outing's distance over time, to check a run's pace (issue #390).
    @ObservationIgnored var distanceTrail = DistanceTrail()
    /// Kilometre boundaries, kept on the outing (#301): they span sports.
    @ObservationIgnored var splitRecorder = SplitRecorder()
    /// Where a session's sets and steps go when it ends (#881): the iPhone.
    @ObservationIgnored var sendDetail: (SessionDetail) -> Void = SessionDetailTransfer.send
    /// The path of the outing, for « Plan » (#312), across every leg.
    @ObservationIgnored let route: WatchRouteStore
    /// The outing's climb, stamped on each leg as it is saved (issue #535).
    @ObservationIgnored let climb: WatchClimbStore
    /// The outing's sensors, kept when the hidden switch asks for it (#727).
    @ObservationIgnored let traces: WatchTraceRecorder
    /// The watch's charge, read at every batch (issue #614).
    @ObservationIgnored let battery: @MainActor () -> BatteryReading
    /// A swim's pool and the water lock it turns on (#751).
    @ObservationIgnored var pool: PoolLength?
    @ObservationIgnored var lockWater: @MainActor () -> Void = { WKInterfaceDevice.current().enableWaterLock() }
    /// The outing was stopped before the battery could stop it (issue #614).
    var endedOnLowBattery = false
    /// What the session tells on its own, without a tap (#1332).
    var notice: WatchSessionNotice?
    /// What the session's pages do to the outing, built once.
    @ObservationIgnored private(set) lazy var actions = WatchSessionActions(self)

    init(
        engine: WorkoutEngine = .live(collecting: .measured),
        savedLegs: @escaping @MainActor (UUID) async -> [WatchWorkoutSegment] = WatchWorkoutSegment.saved(of:),
        detection: WatchActivityDetection = WatchActivityDetection(),
        route: WatchRouteStore = WatchRouteStore(journal: .live),
        climb: WatchClimbStore = WatchClimbStore(),
        battery: @escaping @MainActor () -> BatteryReading = BatteryReading.watch,
        deadline: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.engine = engine
        self.savedLegs = savedLegs
        self.detection = detection
        self.route = route
        self.climb = climb
        traces = WatchTraceRecorder(detection: detection, climb: climb)
        self.battery = battery
        self.deadline = deadline
        // Not `date`: self is not ready before super.init.
        let now = Dependency(\.date).wrappedValue.now
        legStartedAt = now
        strength = WatchStrengthSession(legStartedAt: now)
        super.init()
        route.onFix = { [weak self] fix in self?.hear(fix) }
    }

    /// Begin a fresh session of `activity`; no-op when already active.
    /// Answers whether this call opened the session.
    ///
    /// The activity is a parameter, not a literal, because it decides what
    /// Santé records the session as — and that stamp is permanent (issue
    /// #223). It comes from « Démarrer », « Autre sport », the phone or Siri
    /// (#743); this path is the same either way.
    @discardableResult
    func start(activity: SessionActivity, pool: PoolLength? = nil) async -> Bool {
        guard case .idle = state else { return false }
        // The last outing's failure must not stay on screen through one that
        // works (#1322).
        lastError = nil
        self.pool = pool
        #if DEBUG
        // Capture mode (issue #239): show the seeded session and open nothing.
        // It returns before `engine` is read, so there is no authorization
        // prompt, no `HKWorkoutSession`, no builder — and `sessionHandle` stays
        // nil, which makes `stop()` and `retrySave()` no-ops too. Nothing this
        // path can reach writes to Santé.
        if WatchScreenshotMode.isActive {
            startScreenshotSession()
            return true
        }
        #endif
        guard engine.isAvailable() else {
            lastError = FailureNotice(.start, cause: .unavailable, isOuting: activity.sport.descriptor.isOuting)
            return false
        }
        let types = Self.authorizationTypes(for: activity.sport, hydration: WatchSyncStore.read()?.hydrationEnabled == true)
        let granted = await runOrTrap("autorisation HealthKit", as: .start, isOuting: activity.sport.descriptor.isOuting) {
            try await engine.requestAuthorization(types.write, types.read)
            return true
        }
        // Santé gave the main actor back: a session picked up meanwhile stays
        // the only one (#1554).
        guard granted == true, case .idle = state else { return false }
        return await beginSession(activity: activity)
    }

    /// End the session, save it, and surface a summary — **the only thing that
    /// ends an outing**. On a save failure the builder is kept alive so
    /// « Réessayer » can finish it. A failed split used to end one too, and it
    /// cost a real sortie (see `splitLeg`). The summary comes first, with the
    /// figures known (#1325); `isSaving` stays on until Santé answers.
    func stop() async {
        guard case .active = state, !isEnding else { return }
        isSaving = true
        defer { isSaving = false }
        // A change of sport under way ends first (#1007): stopped in its
        // middle, it opened the next leg after the outing had ended, and left
        // that session running with no screen to stop it.
        await legChange?.value
        guard case .active(let live) = state else { return }
        let end = date.now
        let metrics = closeOuting(live, at: end)
        state = .ended(metrics, saveFailed: false)
        let locations = route.locations
        let saved = await runOrTrap("enregistrement de la séance", as: .save) {
            // No session left is a real state since a failed split stopped
            // ending the outing.
            if let handle = sessionHandle {
                // The phone's word that the outing is over (#278), beside the leg's
                // last writes (#1325), and before the teardown: sending needs a live session.
                let told = Task { [metrics] in await mirrorNow(metrics, at: end, isEnded: true) }
                await writeClosing(on: handle)
                await told.value
                try await bounded(Self.saveDeadline) { try await handle.finish(at: end, route: locations) }
                sessionHandle = nil
            }
            try await saveUnsavedLegs(route: locations)
            return true as Bool
        }
        state = .ended(metrics, saveFailed: saved != true)
        if saved == true { outingSaved() }
    }

    /// Second attempt at saving, after a failed `stop()` or a session that
    /// died by itself. Collection may already be over, only finish is always
    /// retried; the leg ends when the outing did, not at the retry (#1575).
    /// The legs a change of sport left unsaved are tried again with it.
    func retrySave() async {
        guard case .ended(let metrics, saveFailed: true) = state, !isRetrying,
              sessionHandle != nil || !unsavedLegs.isEmpty
        else { return }
        isRetrying = true
        defer { isRetrying = false }
        let locations = route.locations
        let end = closing?.end ?? date.now
        let saved = await runOrTrap("nouvel essai d'enregistrement", as: .save) {
            if let handle = sessionHandle {
                await writeClosing(on: handle)
                try await bounded(Self.saveDeadline) { try await handle.finishEnded(at: end, route: locations) }
                sessionHandle = nil
            }
            try await saveUnsavedLegs(route: locations)
            return true as Bool
        }
        guard saved == true else { return }
        lastError = nil
        state = .ended(metrics, saveFailed: false)
        outingSaved()
    }

    /// Return to idle so a new session can start.
    func reset() {
        detection.stop()
        climb.stop()
        traces.finish()
        route.reset()
        sessionHandle = nil
        unsavedLegs = []
        closing = nil
        finishedLegs = []
        pendingSplit = nil
        resetPause()
        autoPause = nil
        intervals = nil
        saveIntervals()
        endedOnLowBattery = false
        notice = nil
        state = .idle
        lastError = nil
    }

    #if DEBUG
    /// The seeded live session (issue #239), with no session behind it.
    /// Internal so `WatchScreenshotModeTests` can call it on a store built
    /// with a **trap** `WorkoutEngine` — every closure of which fails the
    /// test if called: the runtime proof this path reaches HealthKit not at all.
    func startScreenshotSession() {
        state = .active(ScreenshotSeed.watchSessionMetrics)
    }
    #endif

    /// Make `handle` the leg in flight of an outing whose earlier legs are
    /// `finished`, and show it. Internal for `recover()` (issue #554).
    func adopt(
        _ handle: WorkoutSessionHandle,
        activity: SessionActivity,
        legStartedAt start: Date,
        after finished: [WatchWorkoutSegment],
        outing: UUID? = nil,
        resumingRoute: Bool = false
    ) async {
        if let outing { outingID = outing }
        sessionHandle = handle
        mirrorSchedule = MirrorSendSchedule()
        paceEstimator = PaceEstimator(startingAt: start)
        distanceTrail = DistanceTrail()
        splitRecorder = SplitRecorder()
        heartRateTrace = HeartRateTrace()
        lastHeartRate = nil
        // Beside the start (#912): a locked or distant iPhone must not hold it.
        mirrorOffer = Task { [startMirroring = handle.startMirroring] in await offerMirror(startMirroring) }
        finishedLegs = finished
        legStartedAt = start
        legActivity = activity
        legIdentity = UUID()
        currentLeg = .zero
        currentLegHeartRate = nil
        pendingSplit = nil
        keepsSport = false
        resetPause()
        startAutoPause(for: activity, at: start)
        triathlon = nil
        strength.begin(at: start, countsSets: activity.sport.descriptor.capabilities.contains(.sets))
        intervals = nil
        saveIntervals()
        state = .active(.empty(for: activity, pool: pool, strength: strength.status(at: start)))
        lockWaterIfSwimming(activity)
        beginActivityDetection(from: activity)
        // No GPS, no prompt, without a route (#745).
        if activity.sport.descriptor.tracksRoute { route.start(outing: outingID, resuming: resumingRoute) }
        // The barometer only where it is read (#1043).
        climb.start(clock: { [date] in date.now }, measuring: activity.sport.descriptor.readsAltitude)
    }
}

extension WatchWorkoutStore {
    func ingest(builder: HKLiveWorkoutBuilder) {
        // A closed leg's builder can still deliver one last batch. `currentLeg`
        // now stands for the *new* leg, so writing the old one's totals into it
        // would rewind the screen and double-count against the legs already
        // saved (issue #290).
        guard isCurrentLeg(builder: ObjectIdentifier(builder)) else {
            FouleeLog.session.notice("relevé ignoré, jambe abandonnée")
            return
        }
        guard case .active(var metrics) = state else { return }
        let now = date.now
        // The builder counts **this leg**. Every leg before it is already a
        // saved workout with its own builder, so the outing's figures are the
        // sum — the screen must never fall back to the leg's own counters, or
        // it would reset to zero the moment the sport changed.
        currentLeg = WatchActivityTotals(
            elapsed: builder.elapsedTime(at: now),
            steps: Int(builder.sum(of: .stepCount, in: .count())),
            // The sport the builder records: a triathlon's three distances
            // added, whatever its stage (#754).
            distanceMeters: builder.distanceMeters(of: legActivity.sport),
            activeCalories: Int(builder.sum(of: .activeEnergyBurned, in: .kilocalorie()))
        )
        applyOutingTotals(to: &metrics, at: now)
        lastHeartRate = builder.heartRateReading(at: now)
        currentLegHeartRate = builder.average(of: .heartRate, in: HKUnit(from: "count/min"))
        applyHeartRate(to: &metrics, zone: liveZone.flatMap { $0.builder == ObjectIdentifier(builder) ? $0 : nil }, at: now)
        // A bike sensor's, `nil` without one (#749).
        metrics.power = builder.mostRecent(of: .cyclingPower, in: .watt()).map(Int.init)
        metrics.cadence = builder.mostRecent(of: .cyclingCadence, in: HKUnit(from: "count/min")).map(Int.init)
        metrics.strokes = Int(builder.sum(of: .swimmingStrokeCount, in: .count()))
        state = .active(metrics)
        recordMovement(distanceMeters: metrics.distanceMeters, at: now)
        checkAutoPause(at: now)
        Task {
            await self.splitIfDue(at: now)
            await self.mirrorIfDue(at: now)
            await self.checkBattery()
        }
    }
}

extension WatchWorkoutStore {
    /// A failed session is dead mid-walk: land on the summary with the save
    /// banner instead of leaving `.active` frozen (the error used to go to
    /// `lastError`, rendered only on the idle screen — after `reset()` had
    /// already cleared it). The handle stays alive so "Réessayer" can still
    /// finish the builder.
    func handleSessionFailure(_ message: String, cause: FailureNotice.Cause = .other, from session: ObjectIdentifier? = nil) {
        // A closed leg is *expected* to fail when the next one opens. Reading
        // that as the outing's death ended a real sortie (issue #290).
        // So is a failure while the sport changes: the next leg's session is
        // open before `sessionHandle` names it, and the split's own outcome
        // says whether the closing leg was saved. Read as the outing's death,
        // it ended two real sorties at a walk-to-run switch.
        guard isCurrentLeg(session: session), legChange == nil || session == nil else {
            FouleeLog.session.notice(
                "échec ignoré, jambe abandonnée : \(message, privacy: .public)"
            )
            return
        }
        lastError = FailureNotice(.save, cause: cause, isOuting: currentActivity.sport.descriptor.isOuting, detail: message)
        // The path of issue #256, and the one the console has to survive: the
        // session died on its own, so nothing here chose to stop.
        FouleeLog.session.error("séance interrompue : \(message, privacy: .public)")
        // Nothing here chose to stop, and the outing is closed all the same:
        // its sets go to the iPhone now, and the builder stays alive for
        // « Réessayer », which ends the leg at this instant.
        guard case .active(let live) = state else { return }
        let end = date.now
        let metrics = closeOuting(live, at: end)
        state = .ended(metrics, saveFailed: true)
        // Same debt again: a session that died on its own (issue #278).
        Task { await mirrorNow(metrics, at: end, isEnded: true) }
    }

    /// The log line is the whole of issue #273. `lastError` reaches a screen,
    /// but only sometimes and only while that screen lives — a failed split
    /// mid-outing left nothing behind at all. And HealthKit's own sentence says
    /// nothing about *which* of the six calls funnelling through here produced
    /// it, which is the question a wrist test has to answer.
    ///
    /// - Parameters:
    ///   - step: names the call, for the log only.
    ///   - failure: what the wearer reads it as (#1301): what did not happen
    ///     and what to do, HealthKit's wording kept small underneath.
    ///   - isOuting: the sport about to start; the current one otherwise.
    func runOrTrap<T: Sendable>(
        _ step: StaticString,
        as failure: FailureNotice.Step,
        isOuting: Bool? = nil,
        _ body: () async throws -> T
    ) async -> T? {
        do {
            return try await body()
        } catch {
            trap(step, as: failure, error, isOuting: isOuting)
            return nil
        }
    }

    /// `runOrTrap`'s catch, for a failure that arrives as a value.
    func trap(_ step: StaticString, as failure: FailureNotice.Step, _ error: any Error, isOuting: Bool? = nil) {
        lastError = FailureNotice(failure, error: error, isOuting: isOuting ?? currentActivity.sport.descriptor.isOuting)
        FouleeLog.session.error(
            "\(step, privacy: .public) : \(error.localizedDescription, privacy: .public)"
        )
    }
}

extension WatchWorkoutStore {
    /// Refresh the totals on their own. Split out of `ingest(builder:)` and
    /// internal because that method takes an `HKLiveWorkoutBuilder`, a type no
    /// test can construct — while this half needs none of it.
    func refreshActivityTotals(at now: Date) {
        guard case .active(var metrics) = state else { return }
        applyOutingTotals(to: &metrics, at: now)
        expireHeartRate(in: &metrics, at: now)
        state = .active(metrics)
    }
}
