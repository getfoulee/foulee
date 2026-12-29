import Dependencies
import FouleeDomain
import Foundation

/// Santé's workouts: the sessions Foulée writes, the outings it reads back
/// from every app and watch, their detail and route. One of the three Santé
/// clients, beside `HealthMetricsClient` and `HealthWaterClient`.
///
/// The struct-of-closures shape (Point-Free convention) lets previews and
/// tests swap in deterministic stubs without subclassing or mocking.
nonisolated struct HealthWorkoutsClient: Sendable {
    /// Persists a finished session as an `HKWorkout` (location: outdoor).
    /// The activity type travels on the session (`SessionRecord.activity`) — it
    /// used to be the literal `.walking` here, which is what stamped every
    /// session Foulée ever wrote as a walk (issue #223). Idempotent at the call
    /// site — duplicate saves on the same session are caller-controlled, not
    /// deduplicated here. `route` is attached to it (#1046); one Santé refuses
    /// costs the map, never the workout.
    var saveWorkout: @Sendable (_ session: SessionRecord, _ route: [LocationFix]) async throws -> Void

    /// Workouts of a `WorkoutActivityFilter` type (walk, run, hike) started
    /// in the last `daysBack` days (today included), newest first. Covers
    /// sessions from Foulée, Forme and the Apple Watch — anything in
    /// HealthKit. Pass `1` for today only.
    var recentWorkouts: @Sendable (_ daysBack: Int) async throws -> [WorkoutSummary]

    /// Drill-down for a single workout — heart-rate samples + steps
    /// scoped on the workout's exact window. Re-fetches the underlying
    /// `HKWorkout` by UUID so the queries can use
    /// `predicateForObjects(from: workout)` and avoid catching samples
    /// from before or after the session.
    var workoutDetail: @Sendable (_ summary: WorkoutSummary) async throws -> WorkoutDetail

    /// Deletes the workouts `ids` from Santé (#1048): only ones Foulée wrote
    /// can be, HealthKit refuses the others. The measures Foulée wrote during
    /// them go too, when the wearer lets it (#1145, `WorkoutRemoval`).
    var deleteWorkouts: @Sendable (_ ids: [UUID]) async throws -> Void
        = { _ in }

    /// What changed among Santé's workouts since `anchor` (#890): those
    /// added with an outing leg, those deleted, from any app, and the
    /// anchor of the next read. `nil` reads every workout. Nothing changes
    /// by default.
    var workoutChanges: @Sendable (_ anchor: Data?) async throws -> WorkoutChanges
        = { WorkoutChanges(added: [], deleted: [], anchor: $0) }
}

nonisolated extension HealthWorkoutsClient: DependencyKey {
    /// Stub used in `#Preview`. `liveValue` is supplied in
    /// `HealthWorkoutsClient+Live.swift` so this file stays HealthKit-free.
    static let previewValue = HealthWorkoutsClient(
        saveWorkout: { _, _ in },
        recentWorkouts: { daysBack in previewRecentWorkouts(daysBack: daysBack) },
        workoutDetail: { summary in previewWorkoutDetail(summary: summary) }
    )

    static let testValue = HealthWorkoutsClient(
        saveWorkout: { _, _ in },
        recentWorkouts: { _ in [] },
        workoutDetail: { summary in
            WorkoutDetail(summary: summary, heartRateSamples: [], stepsCount: 0)
        }
    )

    /// Mock detail used in `#Preview`: linear HR ramp from ~95 bpm to
    /// ~115 bpm over the workout, 5 samples per minute, plus a
    /// proportional step count (≈115 steps/min for casual walking).
    private static func previewWorkoutDetail(summary: WorkoutSummary) -> WorkoutDetail {
        let totalSeconds = Int(summary.durationSeconds)
        let sampleStride = 12
        let samples = stride(from: 0, through: totalSeconds, by: sampleStride).map { offset in
            let date = summary.startedAt.addingTimeInterval(TimeInterval(offset))
            let progress = Double(offset) / Double(max(totalSeconds, 1))
            let bpm = Int(95 + progress * 20 + sin(progress * 6) * 4)
            return HeartRateSample(id: UUID(), date: date, bpm: bpm)
        }
        let estimatedSteps = Int(summary.durationSeconds / 60 * 115)
        return WorkoutDetail(
            summary: summary,
            heartRateSamples: samples,
            stepsCount: estimatedSteps
        )
    }

    /// Mock history that covers a full week — today + 2 random "miss"
    /// days in the past so the sheet can showcase both populated days
    /// and the empty-day placeholder.
    private static func previewRecentWorkouts(daysBack: Int) -> [WorkoutSummary] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let skipOffsets: Set<Int> = [3, 5]
        return (0..<daysBack).flatMap { offset -> [WorkoutSummary] in
            guard !skipOffsets.contains(offset) else { return [] }
            let day = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            let start = calendar.date(bySettingHour: 12, minute: 5, second: 0, of: day) ?? day
            let durationMinutes = 22 + offset % 4
            let end = start.addingTimeInterval(TimeInterval(durationMinutes * 60))
            return [
                WorkoutSummary(
                    id: UUID(),
                    startedAt: start,
                    endedAt: end,
                    durationSeconds: TimeInterval(durationMinutes * 60),
                    distanceKm: 1.6 + Double(offset % 3) * 0.2,
                    activeCalories: 120 + offset * 6,
                    sourceName: offset == 0 ? "Foulée" : "Apple Watch de Matthieu"
                )
            ]
        }
    }
}

nonisolated extension DependencyValues {
    var healthWorkouts: HealthWorkoutsClient {
        get { self[HealthWorkoutsClient.self] }
        set { self[HealthWorkoutsClient.self] = newValue }
    }
}
