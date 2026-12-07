import FouleeDomain
import FouleeHealth
import Foundation

/// What the screen shows of a strength session (#876): the sets done, the
/// rest in progress, and the rest the next set will get.
nonisolated struct StrengthStatus: Equatable, Sendable {
    var sets: Int
    /// When the rest in progress ends; `nil` during a set.
    var restUntil: Date?
    var rest: RestDuration
    /// The exercise of the last set, which the next one carries (#878).
    var exerciseName: String?
    /// The last set's reps and load, and what its exercise is done with (#877).
    var reps: Int?
    var loadKilograms: Double?
    var equipment: StrengthEquipment?
}

/// A strength session on the wrist (#876): « Série terminée » closes the set
/// under way and starts the rest, counted down; the next set starts when the
/// rest ends, or on « Passer ».
///
/// Each set is written into the workout as a segment, so Santé keeps the
/// sets inside the session and a relaunch finds them again. The rhythm itself
/// is `StrengthSetTracker`, pure and tested in FouleeDomain.
extension WatchWorkoutStore {
    /// The rest the next set will get: the one last chosen.
    var restDuration: RestDuration {
        RestDurationPreference.read(from: strengthPreferences)
    }

    /// « Série terminée ». Ignored outside a strength session, while saving,
    /// while paused or during a rest.
    func finishSet() async {
        guard case .active = state, !isSaving, !isPaused, var tracker = strength else { return }
        let now = clock()
        let count = tracker.sets.count
        tracker.finishSet(at: now, rest: restDuration)
        guard tracker.sets.count > count, let set = tracker.sets.last else { return }
        strength = tracker
        refreshActivityTotals(at: now)
        guard let handle = sessionHandle else { return }
        do {
            try await handle.addSegment(DateInterval(start: set.start, end: set.end))
        } catch {
            // The set stays on screen; only Santé misses its mark.
            FouleeLog.session.error("série non marquée : \(error.localizedDescription, privacy: .public)")
        }
    }

    /// « Passer »: the next set starts now.
    func skipRest() {
        guard case .active = state else { return }
        strength?.skipRest(at: clock())
        refreshActivityTotals(at: clock())
    }

    /// The rest the next sets get, kept for the next session.
    func chooseRest(_ rest: RestDuration) {
        RestDurationPreference.write(rest, to: strengthPreferences)
        refreshActivityTotals(at: clock())
    }

    /// Ends a rest that is over: called by the screen when its countdown
    /// reaches zero, between two batches from HealthKit.
    func endRestIfDue() {
        refreshActivityTotals(at: clock())
    }

    /// The tracker at `now`, a rest that is over handed to the next set.
    func strengthStatus(at now: Date) -> StrengthStatus? {
        guard strength != nil else { return nil }
        strength?.advance(to: now)
        guard let tracker = strength else { return nil }
        let restUntil: Date? = if case .rest(_, let until) = tracker.phase { until } else { nil }
        let last = tracker.sets.last
        let exercise = last?.exercise.flatMap { exerciseLibrary.exercise($0) }
        return StrengthStatus(
            sets: tracker.sets.count,
            restUntil: restUntil,
            rest: restDuration,
            exerciseName: exercise?.name,
            reps: last?.reps,
            loadKilograms: last?.loadKilograms,
            equipment: exercise?.equipment
        )
    }

    /// The reps and load of the set just done (#877), entered during the
    /// rest; the next sets carry them. `nil` load: body weight.
    func enterSet(reps: Int, loadKilograms: Double?) {
        guard let last = strength?.sets.last else { return }
        strength?.updateLastSet(exercise: last.exercise, reps: reps, loadKilograms: loadKilograms)
        refreshActivityTotals(at: clock())
    }

    /// The catalogue, the person's exercises and the recent ones (#878).
    var exerciseLibrary: StrengthExerciseLibrary {
        StrengthExerciseLibrary(from: strengthPreferences)
    }

    /// Names the last set's exercise, which the next sets carry; `nil` for
    /// « Exercice libre ». The exercise moves to the head of the recent ones.
    func chooseExercise(_ id: StrengthExerciseID?) {
        guard let last = strength?.sets.last else { return }
        strength?.updateLastSet(exercise: id, reps: last.reps, loadKilograms: last.loadKilograms)
        if let id {
            var library = exerciseLibrary
            library.use(id)
            library.write(to: strengthPreferences)
        }
        refreshActivityTotals(at: clock())
    }

    /// « Nouvel exercice »: created, kept, and chosen.
    func createExercise(named name: String) {
        var library = exerciseLibrary
        guard let exercise = library.addCustom(named: name) else { return }
        library.write(to: strengthPreferences)
        chooseExercise(exercise.id)
    }

    /// A strength session picked up after a relaunch: its sets from the
    /// segments HealthKit kept.
    func restoreStrength(startedAt: Date, sets: [DateInterval]) {
        guard strength != nil else { return }
        strength = StrengthSetTracker(start: startedAt, restoring: sets)
    }
}
