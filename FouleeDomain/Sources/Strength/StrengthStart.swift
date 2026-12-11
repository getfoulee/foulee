import Foundation

/// What a set is done on, how many times and under which load: the details a
/// set carries to the next one, and what the wrist asks before a free
/// strength session (#949). Every part is optional, as in `StrengthSet`.
nonisolated public struct StrengthSetDetails: Codable, Equatable, Sendable {
    public var exercise: StrengthExerciseID?
    public var reps: Int?
    /// `nil` for a set at body weight or one with no load entered.
    public var loadKilograms: Double?

    public init(exercise: StrengthExerciseID? = nil, reps: Int? = nil, loadKilograms: Double? = nil) {
        self.exercise = exercise
        self.reps = reps
        self.loadKilograms = loadKilograms
    }

    /// The details of a set done.
    public init(_ set: StrengthSet) {
        self.init(exercise: set.exercise, reps: set.reps, loadKilograms: set.loadKilograms)
    }
}

/// The reps and load of the last set of each exercise, kept on the wrist
/// (#949): « Planifier » offers them again for a first set, so the same
/// workout as last time is one tap.
nonisolated public struct StrengthLastSets: Equatable, Sendable {
    public static let key = "strength.lastSets"

    private var byExercise: [String: StrengthSetDetails]

    public init() {
        byExercise = [:]
    }

    /// What `store` keeps; an unreadable value reads as empty.
    public init(from store: SettingsKeyValueStore) {
        byExercise = (store.object(forKey: Self.key) as? Data)
            .flatMap { try? JSONDecoder().decode([String: StrengthSetDetails].self, from: $0) } ?? [:]
    }

    public func write(to store: SettingsKeyValueStore) {
        store.set(try? JSONEncoder().encode(byExercise), forKey: Self.key)
    }

    /// Keeps the last set of each exercise among `sets`, in the order they
    /// were done. A set with no exercise, or neither reps nor load, says
    /// nothing worth offering again.
    public mutating func record(_ sets: [StrengthSet]) {
        for set in sets.sorted(by: { $0.start < $1.start }) {
            guard let exercise = set.exercise, set.reps != nil || set.loadKilograms != nil else { continue }
            byExercise[exercise.rawValue] = StrengthSetDetails(set)
        }
    }

    /// The first set of `exercise` as « Planifier » offers it: the reps and
    /// load of its last set, or nothing yet, for the entry's defaults.
    /// « La dernière fois : 10 × 40 kg » (#997); `nil` for an exercise never
    /// done, or done with nothing entered.
    public func lastTimeText(of exercise: StrengthExerciseID, locale: Locale = .app) -> String? {
        byExercise[exercise.rawValue].flatMap { setText(reps: $0.reps, loadKilograms: $0.loadKilograms, locale: locale) }
    }

    public func firstSet(of exercise: StrengthExerciseID) -> StrengthSetDetails {
        let last = byExercise[exercise.rawValue]
        return StrengthSetDetails(exercise: exercise, reps: last?.reps, loadKilograms: last?.loadKilograms)
    }
}
