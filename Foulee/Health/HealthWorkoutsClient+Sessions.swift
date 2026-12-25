import Dependencies
import FouleeDomain
import Foundation
import HealthKit

// The résumé's sessions (`HealthWorkoutsClient`): Santé's workouts, plus what
// another source of the day holds that Santé doesn't have yet.

/// Another source of the day's sessions than Santé. The one place a source
/// plugs into the résumé and its detail: `all` lists them, and neither the
/// read below nor its callers name a source.
nonisolated struct OtherSessionSource: Sendable {
    /// Its sessions that start in `window` and that `healthKit`, Santé's
    /// workouts of the same read, doesn't cover at `now`.
    var sessions: @Sendable (_ healthKit: [WorkoutSummary], _ window: Range<Date>, _ now: Date) -> [WorkoutSummary]
    /// The route of one of its sessions, as the detail's map draws it. Empty
    /// for a row that isn't its own.
    var route: @Sendable (_ session: WorkoutSummary) -> [RouteSegment]

    static let all: [OtherSessionSource] = [.garminPending()]
}

/// The résumé's workouts of the last `daysBack` days: Santé's, plus the
/// sessions of the other sources of the day, the parts of an outing the
/// wearer merged stamped as its legs (#549). Newest first.
///
/// The merges are applied here, once, so every reader (the Bilan, the
/// session's highlight, its notification) sees the merged outing.
///
/// `@concurrent` (#786): decoding the merges and the other sources and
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
    return sessions(healthKit, daysBack: daysBack, now: .now, others: OtherSessionSource.all)
}

/// `healthKit` and the sessions of `others` in the last `daysBack` days,
/// newest first. Santé's alone when the window can't be computed.
nonisolated func sessions(
    _ healthKit: [WorkoutSummary],
    daysBack: Int,
    now: Date,
    others: [OtherSessionSource]
) -> [WorkoutSummary] {
    guard let window = Calendar.current.recentDays(daysBack, endingOn: now) else { return healthKit }
    return (healthKit + others.flatMap { $0.sessions(healthKit, window, now) })
        .sorted { $0.startedAt > $1.startedAt }
}

/// The detail of a row HealthKit can't give one for: a session of another
/// source, with the route that source holds, or a workout that disappeared
/// in between.
nonisolated func summaryOnlyDetail(
    of summary: WorkoutSummary,
    others: [OtherSessionSource] = OtherSessionSource.all
) -> WorkoutDetail {
    WorkoutDetail(
        summary: summary,
        heartRateSamples: [],
        stepsCount: summary.steps,
        route: others.lazy.map { $0.route(summary) }.first { !$0.isEmpty } ?? []
    )
}
