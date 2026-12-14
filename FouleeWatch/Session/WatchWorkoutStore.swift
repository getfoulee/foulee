import FouleeDomain
import FouleeHealth
@preconcurrency import HealthKit
import Observation
import SwiftUI
import WatchKit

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
    private(set) var lastError: String?
    /// From the tap on « Arrêter » until the summary: saving takes seconds, and
    /// the screen has to say so — and ignore a second tap (issue #380). Set
    /// by « Annuler la séance » too (#1047), in its own file.
    var isSaving = false
    /// From launch until a session left running is picked up, or found absent
    /// (issue #554): a second launch signal must not recover it twice.
    @ObservationIgnored var isRecovering = false

    /// Internal for `WatchWorkoutStore+Recovery` (issue #554).
    @ObservationIgnored let engine: WorkoutEngine
    /// The legs of an outing Santé already holds (issue #554).
    @ObservationIgnored let savedLegs: @MainActor (_ outingID: UUID) async -> [WatchWorkoutSegment]
    /// The time every pause, leg and batch is dated with. Injected so tests
    /// drive it instead of racing the runner's clock (issue #406): a pause
    /// test once failed because a slow machine took over a second to start a
    /// session.
    @ObservationIgnored let clock: @MainActor () -> Date
    /// How a call to the system is given up on (issue #972): a wait of the
    /// given length, which a test returns at once or never.
    @ObservationIgnored let deadline: @Sendable (Duration) async -> Void
    /// Internal, not private, because `WatchWorkoutStore+Legs` answers « is
    /// this callback about the leg in flight? » from it (issue #290) — and that
    /// question belongs next to the delegates that ask it, not here.
    @ObservationIgnored var sessionHandle: WorkoutSessionHandle?
    /// The mirror offered beside the session, never before it (#912).
    @ObservationIgnored var mirrorOffer: Task<Void, Never>?
    /// The change of sport under way, which `stop()` lets end first (#1007).
    @ObservationIgnored var legChange: Task<Void, Never>?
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
    @ObservationIgnored var legStartedAt: Date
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
    @ObservationIgnored var liveZone: (builder: ObjectIdentifier, number: Int)?
    /// A confirmed change waiting to become a leg (#265): a leg shorter than
    /// `minimumLegDuration` is noise, and each costs a permanent workout.
    /// Dated from the boundary, timed from the decision (#331).
    @ObservationIgnored var pendingSplit: ActivitySwitchDetector.Switch?
    /// Paused time of the leg in flight, and the pause under way (#384).
    @ObservationIgnored var legPausedDuration: TimeInterval = 0
    @ObservationIgnored var pausedSince: Date?
    /// Pauses a ride at a stop (#843); nil for any other sport, or with the
    /// switch off on the iPhone.
    @ObservationIgnored var autoPause: AutoPauseRule?
    /// A triathlon's stage and when it began (#754); nil for any other sport.
    @ObservationIgnored var triathlon: TriathlonProgress?
    /// A strength session's sets, and where its rest and exercises are kept (#876, #878).
    @ObservationIgnored var strength: StrengthSetTracker? {
        // Kept at every change, so a relaunch finds each set's exercise,
        // reps and load (#1005).
        didSet { strengthChanged(from: oldValue) }
    }
    @ObservationIgnored var strengthPreferences: SettingsKeyValueStore = WatchSyncStore.sharedDefaults
    /// What a strength session reads on every HealthKit batch, read once (#1036).
    @ObservationIgnored var strengthReferences: StrengthReferences?
    /// The interval plan under way (#880); nil without one.
    @ObservationIgnored var intervals: IntervalRun?
    /// Whether the iPhone's switch lets a ride pause itself, read as each
    /// outing starts.
    @ObservationIgnored var pausesRidesAtStops: () -> Bool = { WatchSyncStore.read()?.pausesRidesAtStops ?? true }
    /// When a snapshot last went to the phone; nil until the first (issue #278).
    @ObservationIgnored var lastMirrorSendAt: Date?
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
    @ObservationIgnored var trace: DetectionTrace?
    /// Where a finished trace goes: the iPhone, through WatchConnectivity.
    @ObservationIgnored var sendTrace: (DetectionTrace) -> Void = DetectionTraceTransfer.send
    /// Whether the iPhone's hidden switch is on, read as each outing starts.
    @ObservationIgnored var recordsTraces: () -> Bool = { WatchSyncStore.read()?.recordsDetectionTraces == true }
    /// The watch's charge, read at every batch (issue #614).
    @ObservationIgnored let battery: @MainActor () -> BatteryReading
    /// A swim's pool and the water lock it turns on (#751).
    @ObservationIgnored var pool: PoolLength?
    @ObservationIgnored var lockWater: @MainActor () -> Void = { WKInterfaceDevice.current().enableWaterLock() }
    /// The outing was stopped before the battery could stop it (issue #614).
    var endedOnLowBattery = false

    init(
        engine: WorkoutEngine = .live(collecting: .measured),
        savedLegs: @escaping @MainActor (UUID) async -> [WatchWorkoutSegment] = WatchWorkoutSegment.saved(of:),
        detection: WatchActivityDetection = WatchActivityDetection(),
        route: WatchRouteStore = WatchRouteStore(journal: .live),
        climb: WatchClimbStore = WatchClimbStore(),
        battery: @escaping @MainActor () -> BatteryReading = BatteryReading.watch,
        clock: @escaping @MainActor () -> Date = { .now },
        deadline: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.engine = engine
        self.savedLegs = savedLegs
        self.detection = detection
        self.route = route
        self.climb = climb
        self.battery = battery
        self.clock = clock
        self.deadline = deadline
        legStartedAt = clock()
        super.init()
        route.onFix = { [weak self] fix in self?.hear(fix) }
    }

    /// Begin a fresh session of `activity`; no-op when already active.
    ///
    /// The activity is a parameter, not a literal, because it decides what
    /// Santé records the session as — and that stamp is permanent (issue
    /// #223). It comes from « Démarrer », « Autre sport », the phone or Siri
    /// (#743); this path is the same either way.
    func start(activity: SessionActivity, pool: PoolLength? = nil) async {
        guard case .idle = state else { return }
        self.pool = pool
        #if DEBUG
        // Capture mode (issue #239): show the seeded session and open nothing.
        // It returns before `engine` is read, so there is no authorization
        // prompt, no `HKWorkoutSession`, no builder — and `sessionHandle` stays
        // nil, which makes `stop()` and `retrySave()` no-ops too. Nothing this
        // path can reach writes to Santé.
        if WatchScreenshotMode.isActive {
            startScreenshotSession()
            return
        }
        #endif
        guard engine.isAvailable() else {
            lastError = String(localized: "Santé n'est pas disponible sur cet appareil.")
            return
        }
        var writeTypes = Self.writeTypes(for: activity.sport)
        var readTypes = Set(writeTypes.map { $0 as HKObjectType })
        // Starting a walk is the most visible authorization prompt on the
        // watch — ride the water type along when hydration is on, so "J'ai bu"
        // is covered by the same sheet instead of never getting authorized.
        if WatchSyncStore.read()?.hydrationEnabled == true {
            let waterType = HKQuantityType(.dietaryWater)
            writeTypes.insert(waterType)
            readTypes.insert(waterType)
        }
        let granted = await runOrTrap("autorisation HealthKit") {
            try await engine.requestAuthorization(writeTypes, readTypes)
            return true
        }
        guard granted == true else { return }
        await beginSession(activity: activity)
    }

    /// End the session, save it, and surface a summary — **the only thing that
    /// ends an outing**. On a save failure the builder is kept alive so
    /// « Réessayer » can finish it. A failed split used to end one too, and it
    /// cost a real sortie (see `splitLeg`).
    func stop() async {
        guard case .active = state, !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        // A change of sport under way ends first (#1007): stopped in its
        // middle, it opened the next leg after the outing had ended, and left
        // that session running with no screen to stop it.
        await legChange?.value
        guard case .active(var metrics) = state else { return }
        detection.stop()
        route.stop()
        climb.stop()
        let end = clock()
        finishTrace()
        // The set under way when « Arrêter » is touched is a set (#1004).
        if let closed = strength?.close(at: end) {
            metrics.strength = strengthStatus(at: end)
            await markSegment(DateInterval(start: closed.start, end: closed.end))
        }
        let detail = sendSessionDetail(endingAt: end)
        // Close the leg in flight so every leg of the outing has an end, and
        // the summary can give each sport its own figures (issue #265).
        finishedLegs.append(legInFlight(endingAt: end))
        metrics.legs = finishedLegs
        metrics.elapsed = WatchActivityTotals.of(finishedLegs, at: end).elapsed
        // No basis: the summary shows the final duration, not a clock that
        // keeps running (issue #266).
        metrics.timerBasis = nil
        // **Before** the session is torn down: sending needs a live one, and
        // this is the phone's only word that the outing is over (issue #278).
        await mirrorNow(metrics, at: end, isEnded: true)
        // No session left is a real state since a failed split stopped ending
        // the outing: every leg before it is already saved.
        guard let handle = sessionHandle else {
            state = .ended(metrics, saveFailed: false)
            return
        }
        await stampClimb(on: handle, from: legStartedAt, to: end)
        await stamp(detail, on: handle)
        let locations = route.locations
        let saved = await runOrTrap("enregistrement de la séance") {
            try await bounded(Self.saveDeadline) {
                try await handle.finish(at: end, route: locations)
            }
            return true as Bool
        }
        state = .ended(metrics, saveFailed: saved != true)
        if saved == true { sessionHandle = nil }
    }

    /// Second attempt at saving after a failed `stop()`; collection may
    /// already be over, only finish is always retried.
    func retrySave() async {
        guard case .ended(let metrics, saveFailed: true) = state, let handle = sessionHandle else { return }
        let locations = route.locations
        let saved = await runOrTrap("nouvel essai d'enregistrement") {
            if handle.collectionEndDate() == nil {
                let end = clock()
                try await bounded(Self.saveDeadline) { try await handle.endCollection(end) }
            }
            try await bounded(Self.saveDeadline) { try await handle.finishWorkout(locations) }
            return true as Bool
        }
        guard saved == true else { return }
        sessionHandle = nil
        lastError = nil
        state = .ended(metrics, saveFailed: false)
    }

    /// Return to idle so a new session can start.
    func reset() {
        detection.stop()
        climb.stop()
        finishTrace()
        route.reset()
        sessionHandle = nil
        finishedLegs = []
        pendingSplit = nil
        resetPause()
        autoPause = nil
        intervals = nil
        saveIntervals()
        endedOnLowBattery = false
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

    private func beginSession(activity: SessionActivity) async {
        let now = clock()
        outingID = UUID()
        let leg = OutingLeg(outingID: outingID, index: 0)
        startTrace(activity: activity, at: now)
        let handle = await runOrTrap("ouverture de la séance") {
            try await engine.startSession(of: activity, at: now, leg: leg, delegate: self, pool: pool)
        }
        guard let handle else { return }
        await adopt(handle, activity: activity, legStartedAt: now, after: [])
        if activity == .triathlon { enter(.swim, at: now) }
    }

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
        lastMirrorSendAt = nil
        paceEstimator = PaceEstimator()
        distanceTrail = DistanceTrail()
        splitRecorder = SplitRecorder()
        // Beside the start (#912): a locked or distant iPhone must not hold it.
        mirrorOffer = Task { [startMirroring = handle.startMirroring] in await offerMirror(startMirroring) }
        finishedLegs = finished
        legStartedAt = start
        legActivity = activity
        legIdentity = UUID()
        currentLeg = .zero
        currentLegHeartRate = nil
        pendingSplit = nil
        resetPause()
        startAutoPause(for: activity, at: start)
        triathlon = nil
        strength = activity.sport.descriptor.capabilities.contains(.sets) ? StrengthSetTracker(start: start) : nil
        intervals = nil
        saveIntervals()
        saveRoutinePlan()
        state = .active(.empty(for: activity, pool: pool, strength: strengthStatus(at: start)))
        lockWaterIfSwimming(activity)
        beginActivityDetection(from: activity)
        // No GPS, no prompt, without a route (#745).
        if activity.sport.descriptor.tracksRoute { route.start(outing: outingID, resuming: resumingRoute) }
        // The barometer only where it is read (#1043).
        climb.start(clock: clock, measuring: activity.sport.descriptor.readsAltitude)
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
        let now = clock()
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
        metrics.heartRate = builder.mostRecent(of: .heartRate, in: HKUnit(from: "count/min")).map(Int.init)
        currentLegHeartRate = builder.average(of: .heartRate, in: HKUnit(from: "count/min"))
        metrics.heartRateZone = liveZone.flatMap { $0.builder == ObjectIdentifier(builder) ? $0.number : nil }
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
            await self.endIfBatteryCritical()
        }
    }
}

extension WatchWorkoutStore {
    /// A failed session is dead mid-walk: land on the summary with the save
    /// banner instead of leaving `.active` frozen (the error used to go to
    /// `lastError`, rendered only on the idle screen — after `reset()` had
    /// already cleared it). The handle stays alive so "Réessayer" can still
    /// finish the builder.
    func handleSessionFailure(_ message: String, from session: ObjectIdentifier? = nil) {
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
        lastError = message
        // The path of issue #256, and the one the console has to survive: the
        // session died on its own, so nothing here chose to stop.
        FouleeLog.session.error("séance interrompue : \(message, privacy: .public)")
        // Whatever the session's fate, there is nothing left to switch: keep
        // the builder alive for "Réessayer", but let the motion and GPS
        // streams go.
        detection.stop()
        route.stop()
        climb.stop()
        finishTrace()
        guard case .active(let metrics) = state else { return }
        state = .ended(metrics, saveFailed: true)
        // Same debt again — a session that died on its own (issue #278).
        let now = clock()
        Task { await mirrorNow(metrics, at: now, isEnded: true) }
    }

    /// The log line is the whole of issue #273. `lastError` reaches a screen,
    /// but only sometimes and only while that screen lives — a failed split
    /// mid-outing left nothing behind at all. And HealthKit's own sentence says
    /// nothing about *which* of the six calls funnelling through here produced
    /// it, which is the question a wrist test has to answer.
    ///
    /// - Parameter step: names the call, for the log only. `lastError` keeps
    ///   HealthKit's wording, which reads better on a wrist.
    private func runOrTrap<T: Sendable>(
        _ step: StaticString,
        _ body: () async throws -> T
    ) async -> T? {
        do {
            return try await body()
        } catch {
            trap(step, error)
            return nil
        }
    }

    /// `runOrTrap`'s catch, for a failure that arrives as a value.
    func trap(_ step: StaticString, _ error: any Error) {
        lastError = error.localizedDescription
        FouleeLog.session.error(
            "\(step, privacy: .public) : \(error.localizedDescription, privacy: .public)"
        )
    }
}

extension WatchWorkoutStore {
    /// Name the sport being done and total the **outing** — every leg, not the
    /// one in flight (issue #265).
    private func applyOutingTotals(to metrics: inout WatchWorkoutMetrics, at now: Date) {
        let legs = allLegs(at: now)
        metrics.activity = currentActivity
        metrics.legs = legs
        let outing = WatchActivityTotals.of(legs, at: now)
        metrics.elapsed = outing.elapsed
        metrics.steps = outing.steps
        metrics.distanceMeters = outing.distanceMeters
        metrics.activeCalories = outing.activeCalories
        metrics.climbMeters = climb.trail.total.ascent
        metrics.descentMeters = climb.trail.total.descent
        metrics.runs = currentActivity.sport.descriptor.capabilities.contains(.runs) ? climb.runs.runs : nil
        // The instant the clock would have read zero, so the screen can run it
        // on its own between batches (issue #266).
        // None while paused: the clock stands still on `elapsed` (issue #384).
        metrics.timerBasis = pausedSince == nil ? now.addingTimeInterval(-outing.elapsed) : nil
        metrics.isPaused = pausedSince != nil
        metrics.triathlon = triathlon
        metrics.strength = strengthStatus(at: now)
        metrics.intervals = intervalStatus(at: now, elapsed: outing.elapsed, distance: outing.distanceMeters)
        metrics.activityTotals = WatchActivityTotals.of(currentActivity, in: legs, at: now)
        metrics.recentPaceSecondsPerKm = recentPace(at: now)
        splitRecorder.record(distanceMeters: outing.distanceMeters, elapsed: outing.elapsed, steps: outing.steps, activity: currentActivity)
        metrics.splits = splitRecorder.splits
    }

    /// Refresh the totals on their own. Split out of `ingest(builder:)` and
    /// internal because that method takes an `HKLiveWorkoutBuilder`, a type no
    /// test can construct — while this half needs none of it.
    func refreshActivityTotals(at now: Date) {
        guard case .active(var metrics) = state else { return }
        applyOutingTotals(to: &metrics, at: now)
        state = .active(metrics)
    }
}
