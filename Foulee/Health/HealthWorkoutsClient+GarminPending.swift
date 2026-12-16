import Dependencies
import FouleeDomain
import Foundation
import HealthKit

// The Garmin outings Santé doesn't have yet (ADR 0009, D2), on the HealthKit
// side of the résumé and its detail (`HealthWorkoutsClient`).

/// The résumé's workouts of the last `daysBack` days: Santé's, plus the
/// Garmin outings it doesn't have yet (ADR 0009, D2; #479), the parts of an
/// outing the wearer merged stamped as its legs (#549). Newest first.
///
/// The merges are applied here, once, so every reader — the Bilan, the
/// session's highlight, its notification — sees the merged outing.
///
/// `@concurrent` (#786): decoding the merges and the pending outings and
/// sorting a year of workouts would otherwise run on the caller's actor,
/// the main actor for every store.
@concurrent
nonisolated func recentWorkoutSummaries(
    store: HKHealthStore,
    daysBack: Int
) async throws -> [WorkoutSummary] {
    @Dependency(\.outingMerges) var outingMerges
    let healthKit = OutingMerges.applying(
        outingMerges.read(),
        to: try await healthKitWorkoutSummaries(store: store, daysBack: daysBack)
    )
    // Also the window of the Garmin outings Santé doesn't have yet.
    guard let window = Calendar.current.recentDays(daysBack, endingOn: .now) else { return healthKit }
    let pending = GarminPendingOutingStore.remaining(healthKitWorkouts: healthKit.map {
        ActiveMinutes.WorkoutInterval(start: $0.startedAt, duration: $0.durationSeconds)
    })
    return (healthKit + GarminPendingOutings.workouts(pending, startingIn: window))
        .sorted { $0.startedAt > $1.startedAt }
}

/// The detail of a row HealthKit can't give one for: a pending Garmin outing,
/// with the route its watch sent, or a workout that disappeared in between.
nonisolated func summaryOnlyDetail(of summary: WorkoutSummary) -> WorkoutDetail {
    WorkoutDetail(
        summary: summary,
        heartRateSamples: [],
        stepsCount: summary.steps,
        route: GarminPendingOutings.route(of: summary, in: GarminPendingOutingStore.read())
    )
}
