import Foundation

/// One session's work on one exercise (#885).
nonisolated public struct ExerciseSession: Equatable, Sendable {
    public var date: Date
    /// The heaviest load lifted, `nil` at body weight.
    public var maxLoadKilograms: Double?
    /// The reps times the load, added over the sets.
    public var volumeKilograms: Double
    /// The best one-rep max the sets let estimate.
    public var estimatedOneRepMax: Double?
    public var sets: Int
}

/// What the sets kept on the iPhone say about progress (#885). Pure: it
/// reads the details the watch sent, nothing else.
nonisolated public enum StrengthProgress {
    /// The one-rep max a set lets estimate, by Epley's formula: the load
    /// times one plus the reps over thirty. `nil` without reps or load, and
    /// past 12 reps, where the formula says little.
    public static func estimatedOneRepMax(reps: Int?, loadKilograms: Double?) -> Double? {
        guard let reps, let load = loadKilograms, reps > 0, reps <= 12, load > 0 else { return nil }
        return reps == 1 ? load : load * (1 + Double(reps) / 30)
    }

    /// The reps times the load, added over `sets`: a set at body weight or
    /// without its reps adds nothing.
    public static func volumeKilograms(of sets: [StrengthSet]) -> Double {
        sets.reduce(0) { $0 + Double($1.reps ?? 0) * ($1.loadKilograms ?? 0) }
    }

    /// Every session of `exercise`, oldest first.
    public static func history(of exercise: StrengthExerciseID, in details: [SessionDetail]) -> [ExerciseSession] {
        details.compactMap { detail -> ExerciseSession? in
            let sets = detail.strength?.sets.filter { $0.exercise == exercise } ?? []
            guard !sets.isEmpty else { return nil }
            let loads = sets.compactMap(\.loadKilograms).filter { $0 > 0 }
            let volume = volumeKilograms(of: sets)
            let maxes = sets.compactMap { estimatedOneRepMax(reps: $0.reps, loadKilograms: $0.loadKilograms) }
            return ExerciseSession(
                date: detail.start,
                maxLoadKilograms: loads.max(),
                volumeKilograms: volume,
                estimatedOneRepMax: maxes.max(),
                sets: sets.count
            )
        }
        .sorted { $0.date < $1.date }
    }

    /// A record `detail` sets: the exercises whose heaviest load beats every
    /// earlier session's, with that load. A first session sets none.
    public static func records(
        in detail: SessionDetail,
        among details: [SessionDetail]
    ) -> [(exercise: StrengthExerciseID, loadKilograms: Double)] {
        let exercises = (detail.strength?.sets ?? []).compactMap(\.exercise)
        var seen = Set<StrengthExerciseID>()
        return exercises.filter { seen.insert($0).inserted }.compactMap { exercise in
            let history = history(of: exercise, in: details.filter { $0.start <= detail.start })
            guard let current = history.last(where: { $0.date == detail.start })?.maxLoadKilograms else { return nil }
            let earlier = history.filter { $0.date < detail.start }.compactMap(\.maxLoadKilograms)
            guard let best = earlier.max(), current > best else { return nil }
            return (exercise, current)
        }
    }

    /// The strength sets done over `interval`, whatever the exercise (#906).
    public static func setCount(in details: [SessionDetail], during interval: DateInterval) -> Int {
        details.filter { interval.contains($0.start) }.reduce(0) { $0 + ($1.strength?.sets.count ?? 0) }
    }

    /// The sets each muscle group got over `interval`, the main muscle of an
    /// exercise counting whole; the custom exercises the watch sent count by
    /// the group they were made with, unknown ones not at all.
    public static func setsByMuscle(
        in details: [SessionDetail],
        during interval: DateInterval
    ) -> [(group: StrengthMuscleGroup, sets: Int)] {
        var counts: [StrengthMuscleGroup: Int] = [:]
        for detail in details where interval.contains(detail.start) {
            for set in detail.strength?.sets ?? [] {
                guard let group = set.exercise.flatMap(StrengthCatalog.exercise)?.muscles.first else { continue }
                counts[group, default: 0] += 1
            }
        }
        return StrengthMuscleGroup.allCases.compactMap { group in counts[group].map { (group, $0) } }
            .sorted { $0.sets > $1.sets }
    }
}
