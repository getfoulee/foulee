import FouleeDomain
import Foundation

/// A strength session on the wrist (#876): « Commencer la série » starts a
/// set, « Série terminée » closes it and starts the rest, counted down. The
/// next set waits for the person, who may still be on the way to the machine
/// when the rest ends.
///
/// Each set is written into the workout as a segment, so Santé keeps the
/// sets inside the session and a relaunch finds them again. The rhythm itself
/// is `StrengthSetTracker`, pure and tested in FouleeDomain.
extension WatchWorkoutStore {
    /// « Série terminée ». Ignored outside a strength session, while saving,
    /// while paused or during a rest.
    func finishSet() async {
        guard case .active = state, !isEnding, !isPaused, var tracker = strength else { return }
        let now = date.now
        let count = tracker.sets.count
        tracker.finishSet(at: now, rest: restDuration)
        guard tracker.sets.count > count, let set = tracker.sets.last else { return }
        strength = tracker
        saveRoutinePlan()
        refreshActivityTotals(at: now)
        await markSegment(DateInterval(start: set.start, end: set.end))
    }

    /// « Commencer la série »: the next set starts now, cutting short a rest
    /// under way. Ignored while saving or paused.
    func startSet() {
        guard case .active = state, !isEnding, !isPaused, strength != nil else { return }
        strength?.startSet(at: date.now)
        refreshActivityTotals(at: date.now)
    }

    /// « Repos » after a set of a free session (#981).
    func takeRest() {
        strength?.rest(restDuration)
        refreshActivityTotals(at: date.now)
    }

    /// « Changer d'exercice » after a set of a free session (#981): the next set
    /// is done on `id`, with its last reps and load, and waits for
    /// « Commencer la série ».
    func switchExercise(to id: StrengthExerciseID?) {
        strength?.switchExercise(to: id, earlier: id.flatMap { lastSets.firstSet(of: $0) })
        if let id { markUsed(id) }
        refreshActivityTotals(at: date.now)
    }

    /// « Nouvel exercice » from « Changer d'exercice »: created, kept, and next.
    func switchToNewExercise(named name: String) {
        guard let id = addExercise(named: name) else { return }
        switchExercise(to: id)
    }

    /// « −15 s » / « +15 s » during a rest (#1362): the countdown moves, and
    /// in a free session the new length becomes the rest of the next sets.
    /// A routine keeps its own rests. Brought to zero, the rest ends.
    func adjustRest(by delta: TimeInterval) {
        let rest = strength?.adjustRest(by: delta, at: date.now)
        if let rest, strength?.plan == nil {
            RestDurationPreference.write(rest, to: strengthPreferences)
            strengthReferences = nil
        }
        refreshActivityTotals(at: date.now)
    }

    /// « Passer » during a rest (#1362), or its countdown over: the session
    /// waits for « Commencer la série », which nothing starts on its own.
    func endRest() {
        strength?.endRest(at: date.now)
        refreshActivityTotals(at: date.now)
    }

    /// The rest the next sets get, kept for the next session.
    func chooseRest(_ rest: RestDuration) {
        RestDurationPreference.write(rest, to: strengthPreferences)
        strengthReferences = nil
        refreshActivityTotals(at: date.now)
    }

    /// The tracker at `now`, a rest that is over handed to the wait for the
    /// next set.
    func strengthStatus(at now: Date) -> StrengthStatus? {
        guard strength != nil else { return nil }
        strength?.advance(to: now)
        guard let tracker = strength else { return nil }
        let restUntil: Date? = if case .rest(_, let until) = tracker.phase { until } else { nil }
        let restSince: Date? = if case .rest(let since, _) = tracker.phase { since } else { nil }
        let readySince: Date? = if case .ready(let since) = tracker.phase { since } else { nil }
        let awaitsChoice = if case .done = tracker.phase { true } else { false }
        let setStartedAt: Date? = if case .effort(let since) = tracker.phase { since } else { nil }
        let last = tracker.carried
        let exercise = last?.exercise.flatMap { exerciseLibrary.exercise($0) }
        return StrengthStatus(
            sets: tracker.sets.count,
            restUntil: restUntil,
            restSince: restSince,
            readySince: readySince,
            setStartedAt: setStartedAt,
            awaitsChoice: awaitsChoice,
            rest: restDuration,
            doneReps: tracker.sets.last?.reps,
            doneLoadKilograms: tracker.sets.last?.loadKilograms,
            recap: tracker.session.blocks.map { block in
                StrengthRecapLine(
                    name: block.exercise.flatMap { exerciseLibrary.exercise($0)?.name } ?? String(localized: "Exercice libre"),
                    sets: block.text(),
                    spoken: block.spokenText()
                )
            },
            lastTime: last?.exercise.flatMap { lastSets.lastTimeText(of: $0) },
            exerciseName: exercise?.name,
            reps: last?.reps,
            loadKilograms: last?.loadKilograms,
            equipment: exercise?.equipment,
            emptyWeight: last?.exercise.flatMap { gym?.emptyWeight(of: $0) },
            routineName: tracker.plan?.routineName,
            planned: tracker.plan?.current,
            plannedExerciseName: tracker.plan?.current.flatMap { exerciseLibrary.exercise($0.exercise)?.name },
            plannedCount: tracker.plan?.initialCount
        )
    }

    static let routinePlanKey = "session.routinePlan"
    static let strengthKey = "session.strength"

    /// Starts `routine` (#884): a strength routine guides the sets, an
    /// interval routine runs its plan.
    func startRoutine(_ routine: Routine) {
        switch routine.content {
        case .strength(let exercises):
            guard strength != nil else { return }
            strength?.follow(RoutinePlan(routine: routine.name, exercises: exercises))
            saveRoutinePlan()
            refreshActivityTotals(at: date.now)
        case .intervals(_, let plan):
            startIntervals(plan)
        }
    }

    /// « Passer l'exercice » (#884).
    func skipExercise() {
        strength?.skipExercise()
        saveRoutinePlan()
        refreshActivityTotals(at: date.now)
    }

    /// « Ajouter une série » (#884).
    func addPlannedSet() {
        strength?.addSet()
        saveRoutinePlan()
        refreshActivityTotals(at: date.now)
    }

    /// Keeps the routine under way for a relaunch; clears it without one.
    func saveRoutinePlan() {
        strengthPreferences.setEncoded(strength?.plan, forKey: Self.routinePlanKey)
    }

    func savedRoutinePlan() -> RoutinePlan? {
        strengthPreferences.decoded(RoutinePlan.self, forKey: Self.routinePlanKey)
    }

    /// Keeps the whole session under way for a relaunch (#1005), with the
    /// start of its leg to tell it from another; clears it without one.
    func saveStrength() {
        let saved = strength.map { SavedStrength(startedAt: legStartedAt, tracker: $0) }
        strengthPreferences.setEncoded(saved, forKey: Self.strengthKey)
    }

    func savedStrength() -> SavedStrength? {
        strengthPreferences.decoded(SavedStrength.self, forKey: Self.strengthKey)
    }

    /// « Objectif » (#997): the reps and load aimed at for the next set.
    func setTarget(reps: Int, loadKilograms: Double?) {
        strength?.setTarget(reps: reps, loadKilograms: loadKilograms)
        refreshActivityTotals(at: date.now)
    }

    /// The reps and load of the set just done (#877), entered during the
    /// rest; the next sets carry them. `nil` load: body weight.
    func enterSet(reps: Int, loadKilograms: Double?) {
        guard let last = strength?.sets.last else { return }
        strength?.updateLastSet(exercise: last.exercise, reps: reps, loadKilograms: loadKilograms)
        refreshActivityTotals(at: date.now)
    }

    /// Names the last set's exercise, which the next sets carry; `nil` for
    /// « Exercice libre ». The exercise moves to the head of the recent ones.
    func chooseExercise(_ id: StrengthExerciseID?) {
        guard let last = strength?.sets.last else { return }
        strength?.updateLastSet(exercise: id, reps: last.reps, loadKilograms: last.loadKilograms)
        if let id { markUsed(id) }
        refreshActivityTotals(at: date.now)
    }

    /// « Nouvel exercice »: created, kept, and chosen.
    func createExercise(named name: String) {
        guard let id = addExercise(named: name) else { return }
        chooseExercise(id)
    }

    /// A new exercise named `name`, kept for the next sessions; `nil` for a
    /// blank name.
    func addExercise(named name: String) -> StrengthExerciseID? {
        var library = exerciseLibrary
        guard let exercise = library.addCustom(named: name) else { return nil }
        library.write(to: strengthPreferences)
        strengthReferences = nil
        return exercise.id
    }

    /// Moves `id` to the head of the recent exercises.
    private func markUsed(_ id: StrengthExerciseID) {
        var library = exerciseLibrary
        library.use(id)
        library.write(to: strengthPreferences)
        strengthReferences = nil
    }

    /// Chosen before a free session, kept for the next ones (#984).
    func chooseGym(_ id: UUID?) {
        GymPreference.write(id, to: strengthPreferences)
        strengthReferences = nil
        refreshActivityTotals(at: date.now)
    }

    /// The first set of a free session, chosen before it started (#949):
    /// « Premier exercice » and its objective (#997).
    func openStrength(with details: StrengthSetDetails) {
        guard strength != nil else { return }
        strength?.open(with: details)
        if let id = details.exercise { markUsed(id) }
        refreshActivityTotals(at: date.now)
    }

    /// Keeps the last set of each exercise of the session ending, for the
    /// next « La dernière fois » (#949, #997).
    func rememberLastSets() {
        guard let sets = strength?.sets, !sets.isEmpty else { return }
        var last = lastSets
        last.record(sets)
        last.write(to: strengthPreferences)
        strengthReferences = nil
    }

    /// A strength session picked up after a relaunch: as the watch kept it,
    /// when it kept this one (#1005); otherwise its sets from the segments
    /// HealthKit kept, without their details.
    ///
    /// Its routine too, saved before `adopt` cleared it (#884).
    func restoreStrength(startedAt: Date, sets: [DateInterval], plan: RoutinePlan?, saved: SavedStrength?) {
        guard strength != nil else { return }
        if let saved, saved.startedAt == startedAt {
            strength = saved.tracker
        } else {
            strength = StrengthSetTracker(start: startedAt, restoring: sets)
            strength?.follow(plan)
        }
        saveRoutinePlan()
    }
}

/// A strength session kept for a relaunch (#1005), with the start of the leg
/// it belongs to.
nonisolated struct SavedStrength: Codable, Sendable {
    var startedAt: Date
    var tracker: StrengthSetTracker
}
