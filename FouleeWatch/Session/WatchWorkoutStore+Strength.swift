import FouleeDomain
import Foundation

/// A strength session on the wrist (#876): « Commencer la série » starts a
/// set, « Série terminée » closes it and starts the rest, counted down. The
/// next set waits for the person, who may still be on the way to the machine
/// when the rest ends.
///
/// Each set is written into the workout as a segment, so Santé keeps the
/// sets inside the session and a relaunch finds them again. The sets, the
/// routine and the person's choices are `WatchStrengthSession`'s; the store
/// decides when they may change and refreshes the screen after each.
extension WatchWorkoutStore {
    /// « Série terminée ». Ignored outside a strength session, while saving,
    /// while paused or during a rest.
    func finishSet() async {
        guard case .active = state, !isEnding, !isPaused else { return }
        let now = date.now
        guard let set = strength.finishSet(at: now) else { return }
        refreshActivityTotals(at: now)
        await markSegment(DateInterval(start: set.start, end: set.end))
    }

    /// « Commencer la série »: the next set starts now, cutting short a rest
    /// under way. Ignored while saving or paused.
    func startSet() {
        guard case .active = state, !isEnding, !isPaused, strength.tracker != nil else { return }
        strength.startSet(at: date.now)
        refreshNow()
    }

    /// « Repos » after a set of a free session (#981).
    func takeRest() {
        strength.takeRest()
        refreshNow()
    }

    /// « Changer d'exercice » after a set of a free session (#981): the next set
    /// is done on `id`, with its last reps and load, and waits for
    /// « Commencer la série ».
    func switchExercise(to id: StrengthExerciseID?) {
        strength.switchExercise(to: id)
        refreshNow()
    }

    /// « Nouvel exercice » from « Changer d'exercice »: created, kept, and next.
    func switchToNewExercise(named name: String) {
        guard let id = strength.addExercise(named: name) else { return }
        switchExercise(to: id)
    }

    /// « −15 s » / « +15 s » during a rest (#1362): the countdown moves, and
    /// in a free session the new length becomes the rest of the next sets.
    /// A routine keeps its own rests. Brought to zero, the rest ends.
    func adjustRest(by delta: TimeInterval) {
        strength.adjustRest(by: delta, at: date.now)
        refreshNow()
    }

    /// « Passer » during a rest (#1362), or its countdown over: the session
    /// waits for « Commencer la série », which nothing starts on its own.
    func endRest() {
        strength.endRest(at: date.now)
        refreshNow()
    }

    /// The rest the next sets get, kept for the next session.
    func chooseRest(_ rest: RestDuration) {
        strength.chooseRest(rest)
        refreshNow()
    }

    /// Starts `routine` (#884): a strength routine guides the sets, an
    /// interval routine runs its plan.
    func startRoutine(_ routine: Routine) {
        switch routine.content {
        case .strength(let exercises):
            guard strength.follow(RoutinePlan(routine: routine.name, exercises: exercises)) else { return }
            refreshNow()
        case .intervals(_, let plan):
            startIntervals(plan)
        }
    }

    /// « Passer l'exercice » (#884).
    func skipExercise() {
        strength.skipExercise()
        refreshNow()
    }

    /// « Ajouter une série » (#884).
    func addPlannedSet() {
        strength.addPlannedSet()
        refreshNow()
    }

    /// « Objectif » (#997): the reps and load aimed at for the next set.
    func setTarget(reps: Int, loadKilograms: Double?) {
        strength.setTarget(reps: reps, loadKilograms: loadKilograms)
        refreshNow()
    }

    /// The reps and load of the set just done (#877), entered during the
    /// rest; the next sets carry them. `nil` load: body weight.
    func enterSet(reps: Int, loadKilograms: Double?) {
        guard strength.enterSet(reps: reps, loadKilograms: loadKilograms) else { return }
        refreshNow()
    }

    /// Names the last set's exercise, which the next sets carry; `nil` for
    /// « Exercice libre ». The exercise moves to the head of the recent ones.
    func chooseExercise(_ id: StrengthExerciseID?) {
        guard strength.chooseExercise(id) else { return }
        refreshNow()
    }

    /// « Nouvel exercice »: created, kept, and chosen.
    func createExercise(named name: String) {
        guard let id = strength.addExercise(named: name) else { return }
        chooseExercise(id)
    }

    /// Chosen before a free session, kept for the next ones (#984).
    func chooseGym(_ id: UUID?) {
        strength.chooseGym(id)
        refreshNow()
    }

    /// The first set of a free session, chosen before it started (#949):
    /// « Premier exercice » and its objective (#997).
    func openStrength(with details: StrengthSetDetails) {
        guard strength.open(with: details) else { return }
        refreshNow()
    }
}
