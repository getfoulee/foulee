import FouleeHealth
import FouleeDomain
import Foundation
import HealthKit

// HealthKit side of the source-agnostic active minutes (merge rules live in
// `ActiveMinutes`), shared by `HealthMetricsClient` and the background widget
// refresh (`HealthBackgroundDelivery`, `BackgroundStreakRefresh`).

/// Per-day merged active minutes for the last `daysBack` days (today
/// included), oldest → newest, zero-filled. Enumerates the day range itself:
/// on a phone that never produced an `appleExerciseTime` sample the
/// statistics query returns nothing at all, and the merged series must still
/// cover every day so streaks and charts see real zeros. `@concurrent`
/// (#786): the loop runs over up to 379 days, off the caller's actor.
@concurrent
nonisolated func mergedDailyMinutes(
    store: HKHealthStore,
    minutesType: HKQuantityType,
    daysBack: Int
) async throws -> [DailyMinutes] {
    let calendar = Calendar.current
    guard let days = calendar.recentDays(daysBack, endingOn: .now) else { return [] }
    let (start, endOfToday) = (days.lowerBound, days.upperBound)
    async let appleTask = appleMinutesByBucket(
        store: store, type: minutesType, start: start, end: endOfToday, bucket: .day
    )
    async let workoutsTask = workoutIntervals(store: store, start: start, end: endOfToday)
    let appleByDay = try await appleTask
    let workoutsByDay = ActiveMinutes.workoutMinutesByDay(try await workoutsTask, calendar: calendar)
    var output: [DailyMinutes] = []
    var day = start
    while day < endOfToday {
        output.append(DailyMinutes(
            date: day,
            minutes: ActiveMinutes.merged(
                appleMinutes: appleByDay[day] ?? 0,
                workoutMinutes: workoutsByDay[day] ?? 0
            )
        ))
        day = calendar.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(24 * 60 * 60)
    }
    return output
}

/// Today's workout minutes (all activity types, a session begun before
/// midnight counted from midnight) for the `HealthMetrics.activeMinutes` and
/// widget-snapshot merges.
nonisolated func todayWorkoutMinutes(store: HKHealthStore) async throws -> Int {
    let calendar = Calendar.current
    let start = calendar.startOfDay(for: .now)
    let intervals = try await workoutIntervals(store: store, start: start, end: .now)
    return ActiveMinutes.workoutMinutesByDay(intervals, calendar: calendar)[start] ?? 0
}

/// Today's active minutes hour by hour (00:00 → now), oldest → newest and
/// zero-filled. Without it the stats screen showed a Garmin-only user a daily
/// bar at 25 min and an hourly curve flat at zero — the same number, two
/// different answers. The merge rule (and why it is decided on the day's
/// totals rather than hour by hour) lives in `ActiveMinutes`.
nonisolated func mergedHourlyMinutesToday(
    store: HKHealthStore,
    minutesType: HKQuantityType
) async throws -> [MetricPoint] {
    let calendar = Calendar.current
    let start = calendar.startOfDay(for: .now)
    let end = Date.now
    async let appleTask = appleMinutesByBucket(
        store: store, type: minutesType, start: start, end: end, bucket: .hour
    )
    async let workoutsTask = workoutIntervals(store: store, start: start, end: end)
    let minutesByHour = ActiveMinutes.mergedHourlyMinutes(
        appleMinutesByHour: try await appleTask,
        workouts: ActiveMinutes.clipped(try await workoutsTask, to: start..<end),
        calendar: calendar
    )
    var output: [MetricPoint] = []
    var hour = start
    while hour < end {
        output.append(MetricPoint(date: hour, value: Double(minutesByHour[hour] ?? 0)))
        let next = calendar.date(byAdding: .hour, value: 1, to: hour) ?? hour.addingTimeInterval(3_600)
        guard next > hour else { break }
        hour = next
    }
    return output
}

/// Bucket granularity understood by `appleMinutesByBucket`. A closed two-case
/// enum rather than a `Calendar.Component`, so no caller can ask for a
/// granularity the query has no interval for and silently get days back.
nonisolated private enum MinutesBucket {
    case day
    case hour

    /// Interval handed to `HKStatisticsCollectionQuery`.
    var interval: DateComponents {
        switch self {
        case .day: DateComponents(day: 1)
        case .hour: DateComponents(hour: 1)
        }
    }

    /// Calendar component the bucket keys are normalised to.
    var component: Calendar.Component {
        switch self {
        case .day: .day
        case .hour: .hour
        }
    }
}

/// Raw `appleExerciseTime` minutes keyed by bucket start — the merge happens
/// in the callers. Empty when the range has no samples.
/// `HKStatisticsCollectionQuery` merges every source before summing (Apple
/// documented behaviour), so no manual per-source addition happens here.
nonisolated private func appleMinutesByBucket(
    store: HKHealthStore,
    type: HKQuantityType,
    start: Date,
    end: Date,
    bucket: MinutesBucket
) async throws -> [Date: Int] {
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
    return try await withCheckedThrowingContinuation { continuation in
        let query = HKStatisticsCollectionQuery(
            quantityType: type,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum,
            anchorDate: start,
            intervalComponents: bucket.interval
        )
        query.initialResultsHandler = { _, results, error in
            if isNoDataAvailable(error) {
                continuation.resume(returning: [:])
                return
            }
            if let error {
                continuation.resume(throwing: error)
                return
            }
            var minutesByBucket: [Date: Int] = [:]
            results?.enumerateStatistics(from: start, to: end) { statistic, _ in
                let minutes = statistic.sumQuantity()?.doubleValue(for: .minute()) ?? 0
                // Normalize the bucket key through the calendar so it can't
                // drift from the keys the callers enumerate.
                let key = Calendar.current.dateInterval(of: bucket.component, for: statistic.startDate)?.start
                    ?? statistic.startDate
                minutesByBucket[key] = Int(minutes)
            }
            continuation.resume(returning: minutesByBucket)
        }
        store.execute(query)
    }
}

/// The workouts covering part of `start..<end`, which the minutes are counted
/// from: Santé's, plus
/// the Garmin outings it doesn't have yet (ADR 0009, D2). One more interval
/// each, so `ActiveMinutes` unions an outing with Garmin Connect's copy the day
/// it lands instead of counting it twice; the store then lets it go.
nonisolated private func workoutIntervals(
    store: HKHealthStore,
    start: Date,
    end: Date
) async throws -> [ActiveMinutes.WorkoutInterval] {
    let healthKit = try await HealthKitTodaySums.workoutIntervals(store: store, start: start, end: end)
    let pending = GarminPendingOutingStore.remaining(healthKitWorkouts: healthKit)
    return healthKit + GarminPendingOutings.intervals(pending, overlapping: start..<end)
}

/// The latest of the first readable dates of `types` (#1055): the streak
/// needs both its minutes and its workouts. `nil` with the whole history,
/// before iOS 27, or when Santé fails to say: an unknown limit draws nothing.
nonisolated func limitedHistoryStart(store: HKHealthStore, types: Set<HKObjectType>) async -> Date? {
    guard #available(iOS 27, *) else { return nil }
    let dates = await FouleeLog.background.fallback("historique limité") {
        try await store.earliestAuthorizedSampleDate(for: types)
    }
    return dates?.values.max()
}
