import FouleeDomain
import Foundation

/// What the screen shows of a strength session (#876): the sets done, the
/// rest in progress, and the rest the next set will get.
nonisolated struct StrengthStatus: Equatable, Sendable {
    var sets: Int
    /// When the rest in progress ends; `nil` outside a rest.
    var restUntil: Date?
    /// Since when the next set waits for « Commencer la série »; `nil`
    /// during a set or a rest.
    var readySince: Date?
    /// When the set under way started; `nil` outside a set (#994).
    var setStartedAt: Date?
    /// A set of a free session just done, waiting for « Repos » or « Autre
    /// exercice » (#981).
    var awaitsChoice = false
    var rest: RestDuration
    /// The reps and load of the set just done, as entered (#997): « Fait ».
    var doneReps: Int?
    var doneLoadKilograms: Double?
    /// The session so far, exercise by exercise in the order done (#997):
    /// what the summary lists when it ends.
    var recap: [StrengthRecapLine] = []
    /// « La dernière fois : 10 × 40 kg » for the next set's exercise (#997).
    var lastTime: String?
    /// The exercise of the last set, which the next one carries (#878).
    var exerciseName: String?
    /// The last set's reps and load, and what its exercise is done with (#877).
    var reps: Int?
    var loadKilograms: Double?
    var equipment: StrengthEquipment?
    /// What the last set's bar or machine weighs empty in the gym chosen
    /// (#984): the load is then entered as the plates added.
    var emptyWeight: Double?
    /// Under a routine (#884): its name, the set to do next, and how far.
    var routineName: String?
    var planned: PlannedSet?
    var plannedExerciseName: String?
    var plannedCount: Int?

    /// A set just done, or a rest: the screen shows the rest page. The wait
    /// for a set has its own page, and a set its figures (#994).
    var isBetweenSets: Bool {
        awaitsChoice || restUntil != nil
    }

    /// The phase's one action, pinned at the bottom of the page (#1033).
    enum PrimaryAction: Equatable {
        /// « Repos », once a set of a free session is done.
        case rest
        /// « Série terminée », during a set.
        case finishSet
        /// « Commencer la série », during a rest or the wait for a set.
        case startSet
    }

    var primaryAction: PrimaryAction {
        if awaitsChoice { return .rest }
        if restUntil == nil, setStartedAt != nil { return .finishSet }
        return .startSet
    }

    /// The next set as VoiceOver says it (#1035): « Presse à cuisses, série 3 »,
    /// or « Série 3 » without an exercise.
    var spokenNextSet: String {
        let number = sets + 1
        guard let exerciseName else { return String(localized: "Série \(number)") }
        return String(localized: "\(exerciseName), série \(number)")
    }
}

/// One exercise of the summary (#997): « Presse à cuisses », « 10·10·8 × 90 kg ».
nonisolated struct StrengthRecapLine: Equatable, Sendable {
    var name: String
    var sets: String
    var spoken: String
}

/// A strength session on the wrist (#876): « Commencer la série » starts a
/// set, « Série terminée » closes it and starts the rest, counted down. The
/// next set waits for the person, who may still be on the way to the machine
/// when the rest ends.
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
        saveRoutinePlan()
        refreshActivityTotals(at: now)
        await markSegment(DateInterval(start: set.start, end: set.end))
    }

    /// « Commencer la série »: the next set starts now, cutting short a rest
    /// under way. Ignored while saving or paused.
    func startSet() {
        guard case .active = state, !isSaving, !isPaused, strength != nil else { return }
        strength?.startSet(at: clock())
        refreshActivityTotals(at: clock())
    }

    /// « Repos » after a set of a free session (#981).
    func takeRest() {
        strength?.rest(restDuration)
        refreshActivityTotals(at: clock())
    }

    /// « Autre exercice » after a set of a free session (#981): the next set
    /// is done on `id`, with its last reps and load, and waits for
    /// « Commencer la série ».
    func switchExercise(to id: StrengthExerciseID?) {
        strength?.switchExercise(to: id, earlier: id.flatMap { lastSets.firstSet(of: $0) })
        if let id { markUsed(id) }
        refreshActivityTotals(at: clock())
    }

    /// « Nouvel exercice » from « Autre exercice »: created, kept, and next.
    func switchToNewExercise(named name: String) {
        guard let id = addExercise(named: name) else { return }
        switchExercise(to: id)
    }

    /// The rest the next sets get, kept for the next session.
    func chooseRest(_ rest: RestDuration) {
        RestDurationPreference.write(rest, to: strengthPreferences)
        refreshActivityTotals(at: clock())
    }

    /// Ends a rest that is over: called by the screen when its countdown
    /// reaches zero, between two batches from HealthKit, so it shows the
    /// wait for the next set.
    func endRestIfDue() {
        refreshActivityTotals(at: clock())
    }

    /// The tracker at `now`, a rest that is over handed to the wait for the
    /// next set.
    func strengthStatus(at now: Date) -> StrengthStatus? {
        guard strength != nil else { return nil }
        strength?.advance(to: now)
        guard let tracker = strength else { return nil }
        let restUntil: Date? = if case .rest(_, let until) = tracker.phase { until } else { nil }
        let readySince: Date? = if case .ready(let since) = tracker.phase { since } else { nil }
        let awaitsChoice = if case .done = tracker.phase { true } else { false }
        let setStartedAt: Date? = if case .effort(let since) = tracker.phase { since } else { nil }
        let last = tracker.carried
        let exercise = last?.exercise.flatMap { exerciseLibrary.exercise($0) }
        return StrengthStatus(
            sets: tracker.sets.count,
            restUntil: restUntil,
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
            refreshActivityTotals(at: clock())
        case .intervals(_, let plan):
            startIntervals(plan)
        }
    }

    /// « Passer l'exercice » (#884).
    func skipExercise() {
        strength?.skipExercise()
        saveRoutinePlan()
        refreshActivityTotals(at: clock())
    }

    /// « Ajouter une série » (#884).
    func addPlannedSet() {
        strength?.addSet()
        saveRoutinePlan()
        refreshActivityTotals(at: clock())
    }

    /// Keeps the routine under way for a relaunch; clears it without one.
    func saveRoutinePlan() {
        strengthPreferences.set(strength?.plan.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.routinePlanKey)
    }

    func savedRoutinePlan() -> RoutinePlan? {
        (strengthPreferences.object(forKey: Self.routinePlanKey) as? Data)
            .flatMap { try? JSONDecoder().decode(RoutinePlan.self, from: $0) }
    }

    /// Keeps the whole session under way for a relaunch (#1005), with the
    /// start of its leg to tell it from another; clears it without one.
    func saveStrength() {
        let saved = strength.map { SavedStrength(startedAt: legStartedAt, tracker: $0) }
        strengthPreferences.set(saved.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.strengthKey)
    }

    func savedStrength() -> SavedStrength? {
        (strengthPreferences.object(forKey: Self.strengthKey) as? Data)
            .flatMap { try? JSONDecoder().decode(SavedStrength.self, from: $0) }
    }

    /// « Objectif » (#997): the reps and load aimed at for the next set.
    func setTarget(reps: Int, loadKilograms: Double?) {
        strength?.setTarget(reps: reps, loadKilograms: loadKilograms)
        refreshActivityTotals(at: clock())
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
        if let id { markUsed(id) }
        refreshActivityTotals(at: clock())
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
        return exercise.id
    }

    /// Moves `id` to the head of the recent exercises.
    private func markUsed(_ id: StrengthExerciseID) {
        var library = exerciseLibrary
        library.use(id)
        library.write(to: strengthPreferences)
    }

    /// The gyms prepared on the iPhone (#982).
    var gyms: [Gym] {
        GymBookPreference.read(from: strengthPreferences)?.gyms ?? []
    }

    /// The gym empty weights are counted from (#984); `nil` for none.
    var gym: Gym? {
        GymPreference.read(from: strengthPreferences, in: GymBookPreference.read(from: strengthPreferences))
    }

    /// Chosen before a free session, kept for the next ones (#984).
    func chooseGym(_ id: UUID?) {
        GymPreference.write(id, to: strengthPreferences)
        refreshActivityTotals(at: clock())
    }

    /// The reps and load of each exercise's last set (#949).
    var lastSets: StrengthLastSets {
        StrengthLastSets(from: strengthPreferences)
    }

    /// The first set of a free session, chosen before it started (#949):
    /// « Premier exercice » and its objective (#997).
    func openStrength(with details: StrengthSetDetails) {
        guard strength != nil else { return }
        strength?.open(with: details)
        if let id = details.exercise { markUsed(id) }
        refreshActivityTotals(at: clock())
    }

    /// Keeps the last set of each exercise of the session ending, for the
    /// next « La dernière fois » (#949, #997).
    func rememberLastSets() {
        guard let sets = strength?.sets, !sets.isEmpty else { return }
        var last = lastSets
        last.record(sets)
        last.write(to: strengthPreferences)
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
