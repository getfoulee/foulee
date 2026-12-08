import Foundation

/// One set a routine plans (#884).
nonisolated public struct PlannedSet: Codable, Equatable, Sendable {
    public var exercise: StrengthExerciseID
    /// 1-based, within its exercise.
    public var number: Int
    public var ofSets: Int
    public var reps: Int
    public var loadKilograms: Double?
    public var rest: RestDuration

    /// « 10 × 40 kg ».
    public func targetText(locale: Locale = .app) -> String {
        setText(reps: reps, loadKilograms: loadKilograms, locale: locale) ?? ""
    }
}

/// A strength routine under way on the wrist (#884): the sets it plans, in
/// order, and the one to do next. « Passer l'exercice » and « Ajouter une
/// série » change the plan as the session goes.
nonisolated public struct RoutinePlan: Codable, Equatable, Sendable {
    public private(set) var routineName: String
    public private(set) var planned: [PlannedSet]
    public private(set) var index = 0
    /// The sets planned when the routine started, to compare at the end.
    public private(set) var initialCount: Int

    public init(routine name: String, exercises: [RoutineExercise]) {
        routineName = name
        planned = exercises.flatMap { item in
            (1...max(1, item.sets)).map { number in
                PlannedSet(
                    exercise: item.exercise,
                    number: number,
                    ofSets: item.sets,
                    reps: item.reps,
                    loadKilograms: item.loadKilograms,
                    rest: RestDuration(seconds: item.restSeconds).clamped
                )
            }
        }
        initialCount = planned.count
    }

    /// The set to do now; `nil` once the routine is done: the session then
    /// carries on with free sets.
    public var current: PlannedSet? {
        planned.indices.contains(index) ? planned[index] : nil
    }

    public var isDone: Bool {
        current == nil
    }

    /// The set just done: on to the next. Public for the tests.
    public mutating func advance() {
        index = min(index + 1, planned.count)
    }

    /// « Passer l'exercice »: on to the first set of the next exercise.
    public mutating func skipExercise() {
        guard let exercise = current?.exercise else { return }
        while let next = current, next.exercise == exercise { index += 1 }
    }

    /// « Ajouter une série »: one more set of the exercise under way, like
    /// its last one.
    public mutating func addSet() {
        guard let set = current else { return }
        // The exercise's sets are contiguous and numbered from 1.
        let start = index - (set.number - 1)
        let end = min(start + set.ofSets, planned.count)
        var extra = planned[end - 1]
        extra.number = set.ofSets + 1
        planned.insert(extra, at: end)
        for position in start...end {
            planned[position].ofSets = set.ofSets + 1
        }
    }
}
