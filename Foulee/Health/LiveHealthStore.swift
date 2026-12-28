import FouleeHealth
import FouleeDomain
import Foundation
import HealthKit

/// What the three live Santé clients share — `HealthMetricsClient`,
/// `HealthWorkoutsClient` and `HealthWaterClient`: one `HKHealthStore` and the
/// types the app asks for when it opens.
nonisolated enum LiveHealthStore {
    /// The single store behind every live client, as when they were one.
    static let store = HKHealthStore()

    /// The day's metrics, read. Heart rate is read-only and only surfaces in
    /// WorkoutDetailSheet (HR samples scoped to a single HKWorkout) — without
    /// it the workoutDetail query fails with "Authorization not determined".
    /// Water is read+write for the hydration tracker. Routes are read for the
    /// detail map (#319) — refusing them costs the map and nothing else.
    /// Cycling, swimming and snow distances are read for the rides, swims and
    /// days on the slopes in the résumé (#749, #751, #755), asked when the
    /// first of them shows up (#757): `requestSportAuthorization`.
    static let readTypes = Set<HKObjectType>(MetricID.allCases.map(\.quantityType)).union([
        HKQuantityType(.heartRate), HKWorkoutType.workoutType(), HKQuantityType(.dietaryWater),
        HKSeriesType.workoutRoute()
    ])

    /// Workouts with their route (#1046) and water, written.
    static let writeTypes: Set<HKSampleType> = [
        HKWorkoutType.workoutType(), HKSeriesType.workoutRoute(), HKQuantityType(.dietaryWater)
    ]
}

/// HealthKit quantity type and unit for a `MetricID` — or for water
/// (`HealthWaterClient+Live`). The unit is already the display unit.
nonisolated struct HKMetricMapping {
    let type: HKQuantityType
    let unit: HKUnit
}

/// Shared `HKStatisticsCollectionQuery` bridge: cumulative-sum buckets of
/// `mapping`'s type from `start` to `end` at `interval`, in its display unit
/// and zero-filled for empty buckets.
nonisolated func statisticsCollection(
    store: HKHealthStore,
    mapping: HKMetricMapping,
    start: Date,
    end: Date,
    interval: DateComponents
) async throws -> [MetricPoint] {
    let predicate = HKQuery.predicateForSamples(
        withStart: start, end: end, options: .strictStartDate
    )
    return try await withCheckedThrowingContinuation { continuation in
        let query = HKStatisticsCollectionQuery(
            quantityType: mapping.type,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum,
            anchorDate: start,
            intervalComponents: interval
        )
        query.initialResultsHandler = { _, results, error in
            if isNoDataAvailable(error) {
                continuation.resume(returning: [])
                return
            }
            if let error {
                continuation.resume(throwing: error)
                return
            }
            var output: [MetricPoint] = []
            results?.enumerateStatistics(from: start, to: end) { statistic, _ in
                let value = statistic.sumQuantity()?.doubleValue(for: mapping.unit) ?? 0
                output.append(MetricPoint(date: statistic.startDate, value: value))
            }
            continuation.resume(returning: output)
        }
        store.execute(query)
    }
}
