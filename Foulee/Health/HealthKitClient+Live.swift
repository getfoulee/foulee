import Dependencies
import FouleeHealth
import FouleeDomain
import Foundation
import HealthKit

nonisolated extension HealthKitClient {
    /// Real implementation backed by a single shared `HKHealthStore`.
    /// All four metrics are fetched in parallel from midnight to now.
    /// Satisfies the `DependencyKey.liveValue` requirement declared
    /// in `HealthKitClient.swift`.
    static let liveValue: HealthKitClient = {
        let store = HKHealthStore()
        let garminDetector = GarminSourceDetector()

        let dayTypes = MetricID.allCases.map(\.quantityType)
        let minutesType = MetricID.minutes.quantityType
        let heartRateType = HKQuantityType(.heartRate)
        let workoutType = HKWorkoutType.workoutType()
        let waterType = HKQuantityType(.dietaryWater)

        // Heart rate is read-only and only surfaces in WorkoutDetailSheet
        // (HR samples scoped to a single HKWorkout) — without it the
        // workoutDetail query fails with "Authorization not determined".
        // Water is read+write for the hydration tracker. Routes are read for
        // the detail map (#319) — refusing them costs the map and nothing else.
        // Cycling, swimming and snow distances are read for the rides, swims
        // and days on the slopes in the résumé (#749, #751, #755), asked when
        // the first of them shows up (#757): `requestSportAuthorization`.
        let readTypes = Set<HKObjectType>(dayTypes).union([
            heartRateType, workoutType, waterType, HKSeriesType.workoutRoute()
        ])
        let writeTypes: Set<HKSampleType> = [workoutType, waterType]

        return HealthKitClient(
            requestAuthorization: {
                guard HKHealthStore.isHealthDataAvailable() else { return false }
                try await store.requestAuthorization(toShare: writeTypes, read: readTypes)
                return true
            },
            requestSportAuthorization: { sports in
                guard HKHealthStore.isHealthDataAvailable() else { return false }
                let types = Set<HKObjectType>(sports.flatMap(\.distanceTypeIdentifiers).map { HKQuantityType($0) })
                    .subtracting(readTypes)
                guard !types.isEmpty,
                      try await store.statusForAuthorizationRequest(toShare: [], read: types) == .shouldRequest
                else { return false }
                try await store.requestAuthorization(toShare: [], read: types)
                return true
            },
            todayMetrics: {
                async let steps = HealthKitTodaySums.sum(.steps, store: store)
                async let distanceKm = HealthKitTodaySums.sum(.distance, store: store)
                async let minutes = HealthKitTodaySums.sum(.minutes, store: store)
                async let calories = HealthKitTodaySums.sum(.calories, store: store)
                // Same max() as dailyMinutes (see ActiveMinutes): the hero
                // ring must move for a Garmin-only user, not just the streak.
                async let workoutMinutes = todayWorkoutMinutes(store: store)

                return try await HealthMetrics(
                    steps: Int(steps),
                    distanceKm: distanceKm,
                    activeMinutes: ActiveMinutes.merged(appleMinutes: Int(minutes), workoutMinutes: workoutMinutes),
                    activeCalories: Int(calories)
                )
            },
            saveWorkout: { session in
                guard let endedAt = session.endedAt else { return }
                // Whatever the session says it is (#223), indoors or out as the
                // engine says (#1013): Santé keeps this stamp forever and
                // nothing here can rewrite the sessions already saved.
                let config = WorkoutEngine.configuration(for: session.activity)

                let builder = HKWorkoutBuilder(
                    healthStore: store,
                    configuration: config,
                    device: .local()
                )

                try await builder.beginCollection(at: session.startedAt)

                // We deliberately don't write step / distance / energy *samples*
                // here. iOS already records steps and distance from the phone's
                // motion chip, so adding our own would *double-count* the daily
                // totals the Today screen sums back from HealthKit. And Apple
                // Exercise Time is system-computed — third-party apps can't write
                // it at all, so the old `appleExerciseTime` sample is exactly what
                // made `finishWorkout()` fail with an authorization error and drop
                // the whole walk. The system still credits exercise minutes for a
                // saved walking workout, so the streak (which reads exercise
                // minutes) keeps working.
                //
                // Instead we record the walk's own measured numbers as workout
                // *metadata* — metadata isn't summed into any daily total, so it
                // can't double-count, yet it lets the résumé/detail show real
                // values (see WorkoutSummary). Elevation uses the standard key.
                try await builder.addMetadata(session.workoutMetadata)

                try await builder.endCollection(at: endedAt)
                _ = try await builder.finishWorkout()
            },
            dailyMinutes: { daysBack in
                try await mergedDailyMinutes(store: store, minutesType: minutesType, daysBack: daysBack)
            },
            historyStart: {
                await limitedHistoryStart(store: store, types: [minutesType, workoutType])
            },
            recentWorkouts: { daysBack in
                try await recentWorkoutSummaries(store: store, daysBack: daysBack)
            },
            workoutDetail: { summary in
                try await fetchWorkoutDetail(for: summary, store: store)
            },
            metricSeries: { metric, daysBack in
                try await metricCollection(store: store, metric: metric, daysBack: daysBack)
            },
            hourlyToday: { metric in
                try await metricHourlyToday(store: store, metric: metric)
            },
            observeChanges: {
                // The home refreshes itself as it opens (#783).
                healthChangeStream(store: store, types: dayTypes, skipsFirstCall: true)
            },
            observeWaterChanges: {
                healthChangeStream(store: store, types: [waterType])
            },
            logWater: { milliliters in
                // The one write both devices share (#1067); the app asked
                // for access when it opened.
                let written = await WaterLog.logGlassSample(milliliters, store: store, asksAccess: false)
                guard let sample = written.sample else { throw WaterWriteError(outcome: written.outcome) }
                return sample.uuid
            },
            logSyncedWater: { milliliters, date, syncIdentifier in
                try await logWaterOnce(store: store, milliliters: milliliters, date: date, syncIdentifier: syncIdentifier)
            },
            deleteWater: { try await deleteWaterSample(store: store, id: $0) },
            deleteWorkouts: { try await deleteWorkoutObjects(store: store, ids: $0) },
            todayWaterML: {
                let milliliters = try await HealthKitTodaySums.sum(.dietaryWater, unit: .literUnit(with: .milli), store: store)
                return Int(milliliters)
            },
            waterWriteDenied: {
                store.authorizationStatus(for: waterType) == .sharingDenied
            },
            latestBodyMassKg: { await latestBodyMass(store: store) },
            waterToday: { try await waterSamplesToday(store: store) },
            waterSeries: { try await dailyWater(store: store, daysBack: $0) },
            garminStatus: {
                await garminDetector.status(store: store)
            },
            enableBackgroundDelivery: healthBackgroundDeliveryClosure(store: store)
        )
    }()
}

/// HealthKit quantity type and unit for a `MetricID` — or for water
/// (`HealthKitClient+Water`). The unit is already the display unit.
nonisolated struct HKMetricMapping {
    let type: HKQuantityType
    let unit: HKUnit
}

nonisolated private func hkMapping(for metric: MetricID) -> HKMetricMapping {
    HKMetricMapping(type: HKQuantityType(metric.quantityIdentifier), unit: metric.healthKitUnit)
}

/// Daily buckets of `metric` over the last `daysBack` days (today included).
nonisolated private func metricCollection(
    store: HKHealthStore,
    metric: MetricID,
    daysBack: Int
) async throws -> [MetricPoint] {
    // The stats "minutes" series must match the hero and the streak: route
    // through the source-agnostic merge instead of raw appleExerciseTime.
    if metric == .minutes {
        let merged = try await mergedDailyMinutes(
            store: store, minutesType: MetricID.minutes.quantityType, daysBack: daysBack
        )
        return merged.map { MetricPoint(date: $0.date, value: Double($0.minutes)) }
    }
    guard let days = Calendar.current.recentDays(daysBack, endingOn: .now) else { return [] }
    return try await statisticsCollection(
        store: store, mapping: hkMapping(for: metric), start: days.lowerBound, end: days.upperBound,
        interval: DateComponents(day: 1)
    )
}

/// Hourly buckets of `metric` from midnight today through now.
nonisolated private func metricHourlyToday(
    store: HKHealthStore,
    metric: MetricID
) async throws -> [MetricPoint] {
    // Same reason as `metricCollection`: raw appleExerciseTime would show a
    // Garmin-only user an empty hourly curve under a non-zero daily bar.
    if metric == .minutes {
        return try await mergedHourlyMinutesToday(
            store: store, minutesType: MetricID.minutes.quantityType
        )
    }
    let calendar = Calendar.current
    let start = calendar.startOfDay(for: .now)
    return try await statisticsCollection(
        store: store, mapping: hkMapping(for: metric), start: start, end: .now,
        interval: DateComponents(hour: 1)
    )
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

/// Re-fetches the `HKWorkout` matching `summary.id` and pulls heart-rate
/// + step samples scoped to that exact workout via
/// `predicateForObjects(from: workout)` — keeps results clean even when
/// the user wore their Watch outside the walk window.
nonisolated private func fetchWorkoutDetail(
    for summary: WorkoutSummary,
    store: HKHealthStore
) async throws -> WorkoutDetail {
    let window: DateInterval
    // A single workout's own zones (#1056); a regrouped outing has none.
    var zones: HeartRateZones?
    if summary.legs.isEmpty {
        guard !GarminPendingOutings.isPending(summary),
              let workout = try await fetchWorkout(uuid: summary.id, store: store) else {
            // A Garmin outing Santé doesn't have yet (#479), or a workout that
            // disappeared between summary and detail fetch: the summary alone
            // is the detail, with the route the watch sent, so the UI can
            // still render.
            return summaryOnlyDetail(of: summary)
        }
        window = DateInterval(start: workout.startDate, end: workout.endDate)
        zones = heartRateZones(of: workout)
    } else {
        // A regrouped outing (#317) is no single sample: its window is the
        // outing's, first leg to last, so the heart rate and the steps cover
        // every leg the row adds up — not the first one alone.
        window = DateInterval(start: summary.startedAt, end: max(summary.startedAt, summary.endedAt))
    }
    async let hrTask = fetchHeartRateSamples(in: window, store: store)
    // Alongside the heart rate, never in its way: no route is an empty map,
    // not a failed detail.
    async let routeTask = fetchRouteSegments(for: summary, store: store)
    // Foulée walks carry their measured step count in metadata (we don't write
    // step samples); fall back to a query for walks from other sources
    // (Watch, Apple Workouts), leg by leg: the steps of a stop between the
    // parts of a merged outing are not the outing's (#553).
    let steps: Int
    if summary.steps > 0 {
        steps = summary.steps
    } else {
        steps = try await fetchStepsCount(in: OutingBreakdown.stepWindows(of: summary), store: store)
    }
    return WorkoutDetail(
        summary: summary,
        heartRateSamples: try await hrTask,
        stepsCount: steps,
        route: await routeTask,
        heartRateZones: zones
    )
}

nonisolated func fetchWorkout(uuid: UUID, store: HKHealthStore) async throws -> HKWorkout? {
    let predicate = HKQuery.predicateForObject(with: uuid)
    return try await withCheckedThrowingContinuation { continuation in
        let query = HKSampleQuery(
            sampleType: .workoutType(),
            predicate: predicate,
            limit: 1,
            sortDescriptors: nil
        ) { _, samples, error in
            if let error {
                continuation.resume(throwing: error)
                return
            }
            continuation.resume(returning: (samples as? [HKWorkout])?.first)
        }
        store.execute(query)
    }
}

/// Heart-rate samples that landed during the workout's time window.
///
/// We deliberately use a date-range predicate rather than
/// `predicateForObjects(from: workout)` because Apple's Workouts app
/// (Forme) doesn't always attach HR samples to the parent workout — the
/// samples live independently in the HR store. Date-range catches them
/// either way. `HKError.noDataAvailable` is treated as an empty array,
/// not an error.
nonisolated private func fetchHeartRateSamples(
    in window: DateInterval,
    store: HKHealthStore
) async throws -> [HeartRateSample] {
    let predicate = HKQuery.predicateForSamples(
        withStart: window.start,
        end: window.end,
        options: .strictStartDate
    )
    let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
    let bpmUnit = HKUnit(from: "count/min")

    return try await withCheckedThrowingContinuation { continuation in
        let query = HKSampleQuery(
            sampleType: HKQuantityType(.heartRate),
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: [sort]
        ) { _, samples, error in
            if isNoDataAvailable(error) {
                continuation.resume(returning: [])
                return
            }
            if let error {
                continuation.resume(throwing: error)
                return
            }
            let quantitySamples = (samples as? [HKQuantitySample]) ?? []
            let mapped = quantitySamples.map {
                HeartRateSample(
                    id: $0.uuid,
                    date: $0.startDate,
                    bpm: Int($0.quantity.doubleValue(for: bpmUnit).rounded()),
                    device: $0.device?.displayName
                )
            }
            continuation.resume(returning: mapped)
        }
        store.execute(query)
    }
}

/// Total steps recorded during the workout window. Same rationale as
/// `fetchHeartRateSamples`: date-range predicate so we catch steps even
/// when the recording app didn't link them to the workout; treat
/// `HKError.noDataAvailable` as 0 since "0 steps" is the right UI
/// answer when nothing matched.
/// The steps of every window of `windows`, read in parallel and summed.
nonisolated private func fetchStepsCount(
    in windows: [DateInterval],
    store: HKHealthStore
) async throws -> Int {
    try await withThrowingTaskGroup(of: Int.self) { group in
        for window in windows {
            group.addTask {
                Int(try await HealthKitTodaySums.sum(.stepCount, unit: .count(), in: window, store: store))
            }
        }
        return try await group.reduce(0, +)
    }
}

/// All workouts of a `WorkoutActivityFilter` type (walk, run, hike)
/// started in the last `daysBack` days (today included), regardless of
/// which app or device wrote them. Newest first.
nonisolated func healthKitWorkoutSummaries(
    store: HKHealthStore,
    daysBack: Int
) async throws -> [WorkoutSummary] {
    // Activity types *and* date window both come from the filter: this
    // function is private, so anything composed here would be unreachable
    // from a test — which is how #217 shipped in the first place.
    guard let predicate = WorkoutActivityFilter.recentWorkoutsPredicate(
        daysBack: daysBack
    ) else { return [] }
    let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

    return try await withCheckedThrowingContinuation { continuation in
        let query = HKSampleQuery(
            sampleType: .workoutType(),
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: [sort]
        ) { _, samples, error in
            if let error {
                continuation.resume(throwing: error)
                return
            }
            let workouts = (samples as? [HKWorkout]) ?? []
            // The sets the watch kept on its workouts, for those whose
            // transfer never reached this iPhone (#995).
            SessionDetailStore.addMissing(workouts.compactMap { SessionDetail(workoutMetadata: $0.metadata) })
            let summaries = workouts.map(WorkoutSummary.init(workout:))
            continuation.resume(returning: summaries)
        }
        store.execute(query)
    }
}

/// Why a glass did not reach Santé: denied, never asked, or a failed save.
nonisolated private struct WaterWriteError: LocalizedError {
    let outcome: WaterLogOutcome

    var errorDescription: String? { "water not saved: \(outcome)" }
}
