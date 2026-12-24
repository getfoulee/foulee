import Dependencies
import FouleeHealth
import FouleeDomain
import Foundation
import HealthKit

nonisolated extension HealthMetricsClient {
    /// Real implementation on the store the three live clients share
    /// (`LiveHealthStore`). All four metrics are fetched in parallel from
    /// midnight to now. Satisfies the `DependencyKey.liveValue` requirement
    /// declared in `HealthMetricsClient.swift`.
    static let liveValue: HealthMetricsClient = {
        let store = LiveHealthStore.store
        let garminDetector = GarminSourceDetector()

        let dayTypes = MetricID.allCases.map(\.quantityType)
        let minutesType = MetricID.minutes.quantityType
        let workoutType = HKWorkoutType.workoutType()
        let setupReadTypes = LiveHealthStore.readTypes.union([HKQuantityType(.bodyMass)])

        return HealthMetricsClient(
            requestAuthorization: {
                guard HKHealthStore.isHealthDataAvailable() else { return false }
                try await store.requestAuthorization(toShare: LiveHealthStore.writeTypes, read: LiveHealthStore.readTypes)
                return true
            },
            requestSetupAuthorization: {
                guard HKHealthStore.isHealthDataAvailable() else { return false }
                try await store.requestAuthorization(toShare: LiveHealthStore.writeTypes, read: setupReadTypes)
                return true
            },
            needsSetupAuthorization: {
                guard HKHealthStore.isHealthDataAvailable() else { return false }
                return try await store.statusForAuthorizationRequest(
                    toShare: LiveHealthStore.writeTypes, read: setupReadTypes
                ) == .shouldRequest
            },
            requestSportAuthorization: { sports in
                guard HKHealthStore.isHealthDataAvailable() else { return false }
                let types = Set<HKObjectType>(sports.flatMap(\.distanceTypeIdentifiers).map { HKQuantityType($0) })
                    .subtracting(LiveHealthStore.readTypes)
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
            dailyMinutes: { daysBack in
                try await mergedDailyMinutes(store: store, minutesType: minutesType, daysBack: daysBack)
            },
            historyStart: {
                await limitedHistoryStart(store: store, types: [minutesType, workoutType])
            },
            metricSeries: { metric, daysBack in
                try await metricCollection(store: store, metric: metric, daysBack: daysBack)
            },
            hourlyToday: { metric in
                try await metricHourlyToday(store: store, metric: metric)
            },
            latestBodyMassKg: { await latestBodyMass(store: store) },
            observeChanges: {
                // The home refreshes itself as it opens (#783).
                healthChangeStream(store: store, types: dayTypes, skipsFirstCall: true)
            },
            garminStatus: {
                await garminDetector.status(store: store)
            },
            enableBackgroundDelivery: HealthWakes.enableBackgroundDelivery(store: store)
        )
    }()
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
