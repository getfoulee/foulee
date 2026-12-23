import FouleeDomain
import Foundation

/// A strength session's own state on the wrist (#876): its sets, the routine
/// it follows, and what it reads to show them. Owned by `WatchWorkoutStore`,
/// which decides when a set may start or end and refreshes the screen; this
/// type keeps the tracker, saves it for a relaunch at every change, and
/// writes the person's choices — exercises, gym, rest — for the next session.
///
/// The rhythm itself is `StrengthSetTracker`, pure and tested in FouleeDomain.
final class WatchStrengthSession {
    static let routinePlanKey = "session.routinePlan"
    static let strengthKey = "session.strength"

    /// Where the session, its routine and the person's choices are kept. The
    /// store keeps its interval plan here too.
    var preferences: SettingsKeyValueStore
    /// The start of the leg in flight, saved with the tracker to tell it from
    /// another session's (#1005). Kept in step by the store.
    var legStartedAt: Date
    /// The sets, `nil` outside a strength session (#876).
    private(set) var tracker: StrengthSetTracker? {
        // Kept at every change, so a relaunch finds each set's exercise,
        // reps and load (#1005).
        didSet { changed(from: oldValue) }
    }
    /// What a strength session reads on every HealthKit batch, read once (#1036).
    private var cachedReferences: StrengthReferences?

    init(preferences: SettingsKeyValueStore = WatchSyncStore.sharedDefaults, legStartedAt: Date) {
        self.preferences = preferences
        self.legStartedAt = legStartedAt
    }

    // MARK: - The session

    /// A new leg starts: a tracker for a sport counted in sets, none otherwise.
    /// The routine of the last session is cleared.
    func begin(at start: Date, countsSets: Bool) {
        tracker = countsSets ? StrengthSetTracker(start: start) : nil
        saveRoutinePlan()
    }

    /// The session dropped whole (#1047): nothing kept for a relaunch.
    func drop() {
        tracker = nil
        saveRoutinePlan()
    }

    /// « Série terminée »: the set just closed, `nil` when none was under way.
    func finishSet(at now: Date) -> StrengthSet? {
        guard var tracker else { return nil }
        let count = tracker.sets.count
        tracker.finishSet(at: now, rest: restDuration)
        guard tracker.sets.count > count, let set = tracker.sets.last else { return nil }
        self.tracker = tracker
        saveRoutinePlan()
        return set
    }

    func startSet(at now: Date) {
        tracker?.startSet(at: now)
    }

    /// The set under way when the session ends (#1004).
    func close(at end: Date) -> StrengthSet? {
        tracker?.close(at: end)
    }

    func takeRest() {
        tracker?.rest(restDuration)
    }

    func switchExercise(to id: StrengthExerciseID?) {
        tracker?.switchExercise(to: id, earlier: id.flatMap { lastSets.firstSet(of: $0) })
        if let id { markUsed(id) }
    }

    /// A free session keeps the new length for its next sets; a routine keeps
    /// its own rests.
    func adjustRest(by delta: TimeInterval, at now: Date) {
        let rest = tracker?.adjustRest(by: delta, at: now)
        if let rest, tracker?.plan == nil {
            RestDurationPreference.write(rest, to: preferences)
            cachedReferences = nil
        }
    }

    func endRest(at now: Date) {
        tracker?.endRest(at: now)
    }

    func chooseRest(_ rest: RestDuration) {
        RestDurationPreference.write(rest, to: preferences)
        cachedReferences = nil
    }

    /// Follows `plan` (#884); `false` outside a strength session.
    func follow(_ plan: RoutinePlan) -> Bool {
        guard tracker != nil else { return false }
        tracker?.follow(plan)
        saveRoutinePlan()
        return true
    }

    func skipExercise() {
        tracker?.skipExercise()
        saveRoutinePlan()
    }

    func addPlannedSet() {
        tracker?.addSet()
        saveRoutinePlan()
    }

    func setTarget(reps: Int, loadKilograms: Double?) {
        tracker?.setTarget(reps: reps, loadKilograms: loadKilograms)
    }

    /// The reps and load of the set just done (#877); `false` before any set.
    func enterSet(reps: Int, loadKilograms: Double?) -> Bool {
        guard let last = tracker?.sets.last else { return false }
        tracker?.updateLastSet(exercise: last.exercise, reps: reps, loadKilograms: loadKilograms)
        return true
    }

    /// Names the last set's exercise; `false` before any set.
    func chooseExercise(_ id: StrengthExerciseID?) -> Bool {
        guard let last = tracker?.sets.last else { return false }
        tracker?.updateLastSet(exercise: id, reps: last.reps, loadKilograms: last.loadKilograms)
        if let id { markUsed(id) }
        return true
    }

    /// A new exercise named `name`, kept for the next sessions; `nil` for a
    /// blank name.
    func addExercise(named name: String) -> StrengthExerciseID? {
        var library = exerciseLibrary
        guard let exercise = library.addCustom(named: name) else { return nil }
        library.write(to: preferences)
        cachedReferences = nil
        return exercise.id
    }

    func chooseGym(_ id: UUID?) {
        GymPreference.write(id, to: preferences)
        cachedReferences = nil
    }

    /// The first set of a free session, chosen before it started (#949).
    func open(with details: StrengthSetDetails) -> Bool {
        guard tracker != nil else { return false }
        tracker?.open(with: details)
        if let id = details.exercise { markUsed(id) }
        return true
    }

    /// Keeps the last set of each exercise of the session ending, for the
    /// next « La dernière fois » (#949, #997).
    func rememberLastSets() {
        guard let sets = tracker?.sets, !sets.isEmpty else { return }
        var last = lastSets
        last.record(sets)
        last.write(to: preferences)
        cachedReferences = nil
    }

    /// A strength session picked up after a relaunch: as the watch kept it,
    /// when it kept this one (#1005); otherwise its sets from the segments
    /// HealthKit kept, without their details, and its routine.
    func restore(startedAt: Date, sets: [DateInterval], plan: RoutinePlan?, saved: SavedStrength?) {
        guard tracker != nil else { return }
        if let saved, saved.startedAt == startedAt {
            tracker = saved.tracker
        } else {
            tracker = StrengthSetTracker(start: startedAt, restoring: sets)
            tracker?.follow(plan)
        }
        saveRoutinePlan()
    }

    /// Moves `id` to the head of the recent exercises.
    private func markUsed(_ id: StrengthExerciseID) {
        var library = exerciseLibrary
        library.use(id)
        library.write(to: preferences)
        cachedReferences = nil
    }

    // MARK: - Kept for a relaunch

    /// Keeps the routine under way for a relaunch; clears it without one.
    private func saveRoutinePlan() {
        preferences.setEncoded(tracker?.plan, forKey: Self.routinePlanKey)
    }

    func savedRoutinePlan() -> RoutinePlan? {
        preferences.decoded(RoutinePlan.self, forKey: Self.routinePlanKey)
    }

    func savedStrength() -> SavedStrength? {
        preferences.decoded(SavedStrength.self, forKey: Self.strengthKey)
    }

    /// Keeps the session for a relaunch at every change, with the start of
    /// its leg; a session starting or ending reads the references afresh.
    private func changed(from old: StrengthSetTracker?) {
        if tracker != old {
            let saved = tracker.map { SavedStrength(startedAt: legStartedAt, tracker: $0) }
            preferences.setEncoded(saved, forKey: Self.strengthKey)
        }
        if tracker == nil || old == nil { cachedReferences = nil }
    }

    // MARK: - References

    /// The references, kept while a strength session runs; read afresh
    /// outside one.
    private var references: StrengthReferences {
        if let cachedReferences { return cachedReferences }
        let read = StrengthReferences(from: preferences)
        if tracker != nil { cachedReferences = read }
        return read
    }

    /// Drops the kept references, read again when next needed: the iPhone
    /// may have sent new exercises or gyms.
    func forgetReferences() {
        cachedReferences = nil
    }

    /// The rest the next set will get: the one last chosen.
    var restDuration: RestDuration { references.rest }

    /// The catalogue, the person's exercises and the recent ones (#878).
    var exerciseLibrary: StrengthExerciseLibrary { references.library }

    /// The reps and load of each exercise's last set (#949).
    var lastSets: StrengthLastSets { references.lastSets }

    /// The gyms prepared on the iPhone (#982).
    var gyms: [Gym] { references.gymBook?.gyms ?? [] }

    /// The gym empty weights are counted from (#984); `nil` for none.
    var gym: Gym? { references.gym }
}

extension WatchStrengthSession {
    /// The tracker at `now`, a rest that is over handed to the wait for the
    /// next set.
    func status(at now: Date) -> StrengthStatus? {
        guard tracker != nil else { return nil }
        tracker?.advance(to: now)
        guard let tracker else { return nil }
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
}

/// A strength session kept for a relaunch (#1005), with the start of the leg
/// it belongs to.
nonisolated struct SavedStrength: Codable, Sendable {
    var startedAt: Date
    var tracker: StrengthSetTracker
}

/// What a strength session reads to show its sets (#1036): the exercises,
/// each one's last sets, the gyms and the rest chosen. Read once while the
/// session runs instead of on every HealthKit batch, and read again after
/// the watch writes one of them or the iPhone sends new ones.
nonisolated struct StrengthReferences {
    var library: StrengthExerciseLibrary
    var lastSets: StrengthLastSets
    var gymBook: GymBook?
    var gym: Gym?
    var rest: RestDuration

    init(from store: SettingsKeyValueStore) {
        library = StrengthExerciseLibrary(from: store)
        lastSets = StrengthLastSets(from: store)
        gymBook = GymBookPreference.read(from: store)
        gym = GymPreference.read(from: store, in: gymBook)
        rest = RestDurationPreference.read(from: store)
    }
}
