import FouleeHealth
import FouleeDomain
@preconcurrency import HealthKit

/// Which leg is which.
///
/// Two questions that have nothing to do with the state machine: what HealthKit
/// stamps a leg with, and whether a callback is about the leg in flight.
///
/// The second one is the whole of issue #290. Since issue #265 an outing opens
/// one session per leg and the store is the delegate of every one of them, so
/// « which leg is this about? » has to be asked on each callback. It was not,
/// and the answer was assumed to be « the current one » — false for exactly as
/// long as a closed session takes to finish dying, which is the window a switch
/// lives in. A real sortie ended there.
extension WatchWorkoutStore {
    // The live workout builder saves the metrics its data source collects
    // (heart rate, active energy, distance…) as part of the workout, so we must
    // be authorized to *share* them — sharing only `workoutType` makes
    // `finishWorkout()` fail with an authorization error. Unlike the phone, the
    // watch is the authoritative source during a workout, so these don't
    // double-count the daily totals.
    //
    // Derived from `WorkoutEngine.collectedTypes` rather than spelled out
    // again: the set that must be authorized *is* the set the data source
    // collects. The route rides along (issue #312); refusing it costs the
    // map, never the workout.
    //
    // Asked sport by sport, at its first start (#757): a swimmer is not asked
    // for a bike's power. An outing that follows the gait asks for the walk's
    // and the run's at once, since it changes between them on the way (#265).
    nonisolated static func writeTypes(for sport: SportID) -> Set<HKSampleType> {
        let sports: [SportID] = sport.descriptor.followsGaitChanges ? [sport, .walking, .running] : [sport]
        return Set(sports.flatMap { WorkoutEngine.collectedTypes(for: $0) }.map { $0 as HKSampleType })
            .union([HKWorkoutType.workoutType(), HKSeriesType.workoutRoute()])
    }

    /// What a start asks Santé for. Starting a walk is the most visible
    /// authorization prompt on the watch — the water type rides along when
    /// hydration is on, so « J'ai bu » is covered by the same sheet instead of
    /// never getting authorized.
    nonisolated static func authorizationTypes(
        for sport: SportID,
        hydration: Bool
    ) -> (write: Set<HKSampleType>, read: Set<HKObjectType>) {
        var write = writeTypes(for: sport)
        var read = Set(write.map { $0 as HKObjectType })
        if hydration {
            let waterType = HKQuantityType(.dietaryWater)
            write.insert(waterType)
            read.insert(waterType)
        }
        return (write, read)
    }

    /// The shortest stretch that deserves a workout of its own.
    ///
    /// Chosen with the user, and low on purpose: they would rather tidy an
    /// occasional stray workout than lose the accuracy of a boundary. Below
    /// this a leg is shorter than the gap between two readings — noise, not an
    /// observation.
    static let minimumLegDuration: TimeInterval = 15

    /// The shortest **run** worth recording — three times the walk's
    /// (issue #390).
    ///
    /// The two mistakes do not cost the same. A missed walk is a run that goes
    /// on a little longer; a phantom run is a workout in Santé that never
    /// happened, at a pace nobody runs — 60 m in 1'19" in the middle of a walk.
    /// A real run lasts; crossing a street at a trot does not. Waiting costs no
    /// accuracy: the cut is still dated from where the run began (ADR 0002, D7).
    static let minimumRunDuration: TimeInterval = 45

    /// How long a change to `activity` has to hold before it is recorded.
    static func minimumLegDuration(becoming activity: SessionActivity) -> TimeInterval {
        activity == .running ? minimumRunDuration : minimumLegDuration
    }

    /// Offer the leg to the paired iPhone, and never lose a sortie over it
    /// (issue #277).
    ///
    /// **Deliberately swallowed, deliberately logged.** Mirroring is what lets
    /// the phone show the outing; it is not what records it. A phone that is
    /// off, unpaired, out of range or simply refusing has no business ending a
    /// walk that the wrist is measuring perfectly well.
    ///
    /// The log line is the point. Nothing about this path can be exercised in a
    /// simulator — `HKWorkoutSession` needs a real watch — so the first outing
    /// on a wrist is the test, and it has to leave a trace either way.
    ///
    /// Takes the session's `startMirroring` rather than the handle: run in a
    /// task beside the start (#912), it must not keep the session alive.
    func offerMirror(_ startMirroring: @escaping @MainActor () async throws -> Void) async {
        do {
            // Bounded (#1007): a change of sport awaits it, and `stop()` the change.
            try await bounded(Self.sideDeadline) { try await startMirroring() }
            mirrorSchedule.isRefused = false
            FouleeLog.session.notice("miroir offert à l'iPhone")
        } catch {
            // Nothing to build the snapshots for until the next leg (#1480).
            mirrorSchedule.isRefused = true
            FouleeLog.session.error(
                "miroir refusé : \(error.localizedDescription, privacy: .public)"
            )
        }
    }

    /// Whether a HealthKit callback concerns the leg in flight (issue #290).
    ///
    /// `nil` is accepted: it means the caller had no session to name, which is
    /// how a test drives these paths and how a failure belonging to no session
    /// at all still reaches the screen.
    func isCurrentLeg(session id: ObjectIdentifier?) -> Bool {
        guard let id else { return true }
        return id == sessionHandle?.sessionID
    }

    /// The builder is a different object from its session, so a different
    /// identity — and the metrics path needs filtering just as much as the
    /// failure path does.
    func isCurrentLeg(builder id: ObjectIdentifier?) -> Bool {
        guard let id else { return true }
        return id == sessionHandle?.builderID
    }

    /// Cut the outing here, if a queued change has held long enough.
    ///
    /// Called from `ingest`, so it runs at HealthKit's own pace rather than on
    /// a timer of its own — there is nothing to decide between two batches.
    /// Internal so a test can drive it with an explicit clock — `ingest` takes
    /// an `HKLiveWorkoutBuilder`, which no test can build.
    func splitIfDue(at now: Date) async {
        guard case .active = state, !isEnding,
              let pending = pendingSplit,
              // From the decision, never from the back-dated boundary: a
              // switch noticed late would otherwise be cut on arrival, before
              // any reading could contradict it (issue #331).
              now.timeIntervalSince(pending.confirmedAt) >= Self.minimumLegDuration(becoming: pending.activity)
        else { return }
        pendingSplit = nil
        // A run at a walking pace is not one (issue #390): the leg stays whole.
        guard pending.activity != .running || isPlausibleRun(since: pending.date, until: now) else {
            return dropImplausibleRun(at: now)
        }
        let change = Task { await splitLeg(to: pending.activity, at: pending.date) }
        legChange = change
        await change.value
        legChange = nil
        // A change detected meanwhile was kept whatever it led to: one back
        // to the sport the leg now records is moot.
        if pendingSplit?.activity == legActivity { pendingSplit = nil }
    }

    /// Every leg of the outing: those already saved, plus the one in flight —
    /// which alone carries the pedometer's live cadence (issue #331).
    func allLegs(at now: Date) -> [WatchWorkoutSegment] {
        var inFlight = legInFlight(endingAt: nil)
        inFlight.liveCadence = detection.cadence(at: now)
        return finishedLegs + [inFlight]
    }

    func legInFlight(endingAt end: Date?) -> WatchWorkoutSegment {
        WatchWorkoutSegment(
            id: legIdentity,
            activity: legActivity,
            start: legStartedAt,
            end: end,
            steps: currentLeg.steps,
            distanceMeters: currentLeg.distanceMeters,
            activeCalories: currentLeg.activeCalories,
            pausedDuration: legPausedDuration,
            pausedSince: pausedSince,
            averageHeartRate: currentLegHeartRate
        )
    }

    /// Change the outing's sport at `boundary`: the engine saves the leg in
    /// flight and opens the next one there (#730, ADR 0002 D7), each step
    /// given up on after `saveDeadline` (ADR 0029, D3).
    ///
    /// **A failure here never costs what came before, nor what comes after.**
    /// The session of the leg before is over once the engine has tried to
    /// close it, saved or not. A leg that was not saved keeps its builder
    /// among `unsavedLegs`, which the end of the outing saves; it is counted
    /// once, as a finished leg (#1360). A next leg that will not open leaves
    /// the outing going without measure, with the reason on screen. Nothing
    /// but « Terminer » ends an outing: a failed split that ended one cost a
    /// real sortie.
    func splitLeg(to activity: SessionActivity, at boundary: Date) async {
        guard let handle = sessionHandle else { return }
        // What the leg had paused before the change: a pause that lands
        // while it is written belongs to the next leg.
        let pausedBefore = legPausedDuration
        await stampClimb(on: handle, from: legStartedAt, to: boundary)
        let wait = deadline
        let change = await engine.changeSport(
            of: (handle, route.locations),
            at: boundary,
            to: (activity, OutingLeg(outingID: outingID, index: finishedLegs.count + 1)),
            delegate: self,
            expiringAfter: { await wait(Self.saveDeadline) }
        )
        var closed = legInFlight(endingAt: boundary)
        closed.pausedDuration = pausedBefore
        closed.pausedSince = nil
        finishedLegs.append(closed)
        if let error = change.unsaved {
            unsavedLegs.append(UnsavedLeg(handle: handle, end: boundary))
            FouleeLog.session.error(
                "jambe non enregistrée, gardée pour la fin : \(error.localizedDescription, privacy: .public)"
            )
        }
        // The leg in flight is the new one before anything else is awaited
        // (#1357): the new builder's readings are accepted from here, and
        // with the closed leg still in flight as well as finished, the outing
        // counted its time twice, a running stretch longer than its
        // kilometre, said aloud.
        legStartedAt = boundary
        legActivity = activity
        legIdentity = UUID()
        currentLeg = .zero
        // The new builder counts from the boundary (#1284).
        paceEstimator = PaceEstimator(startingAt: boundary)
        currentLegHeartRate = nil
        switch change.next {
        case .failure(let error):
            sessionHandle = nil
            carryPause(to: nil, pausedBefore: pausedBefore)
            trap("ouverture de la jambe suivante", as: .record, error)
            FouleeLog.session.error("jambe suivante non ouverte, la sortie continue sans mesure")
        case .success(let next):
            sessionHandle = next
            carryPause(to: next, pausedBefore: pausedBefore)
            // Each leg is its own session, so each one has to be offered again:
            // the mirror does not survive the session it was opened on (#277).
            await offerMirror(next.startMirroring)
            await mirrorSwitch()
        }
    }
}
