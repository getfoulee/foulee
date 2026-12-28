import Dependencies
import FouleeHealth
import FouleeDomain
import Foundation
import HealthKit

nonisolated extension HealthWorkoutsClient {
    /// Real implementation on the store the three live clients share
    /// (`LiveHealthStore`). Satisfies the `DependencyKey.liveValue`
    /// requirement declared in `HealthWorkoutsClient.swift`.
    static let liveValue: HealthWorkoutsClient = {
        let store = LiveHealthStore.store
        return HealthWorkoutsClient(
            saveWorkout: { session, route in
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
                guard let workout = try await builder.finishWorkout() else { return }
                await WorkoutEngine.saveRoute(route.map(\.location), for: workout, in: store)
            },
            recentWorkouts: { daysBack in
                try await recentWorkoutSummaries(store: store, daysBack: daysBack)
            },
            workoutDetail: { summary in
                try await fetchWorkoutDetail(for: summary, store: store)
            },
            deleteWorkouts: { try await deleteWorkoutObjects(store: store, ids: $0) },
            workoutChanges: { try await healthKitWorkoutChanges(store: store, anchor: $0) }
        )
    }()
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

/// Santé's workouts added and deleted since `anchor` (#890), read with an
/// anchored query: the deletions come as bare identifiers, the additions
/// keep only their outing leg. No predicate: a deleted workout keeps
/// nothing a predicate could match. An anchor that no longer unarchives
/// reads everything again, which forgets nothing. `@concurrent`: the first
/// read goes through every workout in Santé.
@concurrent
nonisolated private func healthKitWorkoutChanges(store: HKHealthStore, anchor: Data?) async throws -> WorkoutChanges {
    let start = anchor.flatMap { try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: $0) }
    let descriptor = HKAnchoredObjectQueryDescriptor(predicates: [.workout()], anchor: start)
    let result = try await descriptor.result(for: store)
    let added = result.addedSamples.compactMap { workout in
        OutingLeg(metadata: workout.metadata).map { WorkoutLegLink(workoutID: workout.uuid, leg: $0) }
    }
    return WorkoutChanges(
        added: added,
        deleted: result.deletedObjects.map(\.uuid),
        anchor: try NSKeyedArchiver.archivedData(withRootObject: result.newAnchor, requiringSecureCoding: true)
    )
}

/// Delete the workouts `ids` (#1048). The samples a watch builder tied to
/// them stay: the iPhone may not write those types.
nonisolated private func deleteWorkoutObjects(store: HKHealthStore, ids: [UUID]) async throws {
    let predicate = HKQuery.predicateForObjects(with: Set(ids))
    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
        store.deleteObjects(of: HKObjectType.workoutType(), predicate: predicate) { _, _, error in
            if let error {
                continuation.resume(throwing: error)
            } else {
                continuation.resume()
            }
        }
    }
}
