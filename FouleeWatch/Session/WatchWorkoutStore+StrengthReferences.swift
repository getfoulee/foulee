import FouleeDomain
import Foundation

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

extension WatchWorkoutStore {
    /// The references, kept while a strength session runs; read afresh
    /// outside one.
    var references: StrengthReferences {
        if let strengthReferences { return strengthReferences }
        let read = StrengthReferences(from: strengthPreferences)
        if strength != nil { strengthReferences = read }
        return read
    }

    /// Keeps the session for a relaunch at every change; a session starting
    /// or ending reads the references afresh.
    func strengthChanged(from old: StrengthSetTracker?) {
        if strength != old { saveStrength() }
        if strength == nil || old == nil { strengthReferences = nil }
    }

    /// Drops the kept references, read again when next needed: the iPhone
    /// may have sent new exercises or gyms.
    func forgetStrengthReferences() {
        strengthReferences = nil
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
