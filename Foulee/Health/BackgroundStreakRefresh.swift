import FouleeHealth
import FouleeDomain
import Foundation
@preconcurrency import HealthKit
import os

/// One deep query at a time. The rule above is check-then-act — the stamp only
/// lands once the history came back — so a Garmin sync delivering a dozen
/// workouts within seconds would otherwise start a dozen concurrent
/// 379-bucket queries, exactly the cost the throttle exists to avoid. A wake
/// that can't claim it keeps the stored streak. Same shape as
/// `backgroundObserversStarted`.
nonisolated private let recomputeInFlight = OSAllocatedUnfairLock(initialState: false)

/// The streak to publish with this wake's snapshot, or nil to keep the stored
/// one — either the wake can't have changed it, another wake is already
/// recomputing, or HealthKit refused to answer (a locked phone must not
/// publish a zero streak).
///
/// Same history window, same merge and the same `StreakCalculator` entry point
/// as `TodayStore.makeSnapshot`, so the background value can't drift from the
/// one the app shows; and the same « at least » when Santé shares only part
/// of the history (#1149).
nonisolated func recomputedBackgroundStreak(
    store: HKHealthStore,
    storedDay: Date?,
    storedMinutes: Int,
    todayMinutes: Int,
    wake: BackgroundStreakRefresh.Wake
) async -> (days: Int, isAtLeast: Bool)? {
    let defaults = UserDefaults.standard
    let preferences = BackgroundStreakRefresh.preferences(defaults: defaults)
    let now = Date.now
    let trigger = BackgroundStreakRefresh.Trigger(
        storedDay: storedDay,
        storedMinutes: storedMinutes,
        todayMinutes: todayMinutes,
        goalMinutes: preferences.goalMinutes,
        wake: wake,
        lastRecomputeAt: BackgroundStreakRefresh.lastRecomputeAt(defaults: defaults, now: now),
        pendingCrossing: BackgroundStreakRefresh.pendingGoalCrossing(defaults: defaults, now: now),
        now: now
    )
    // Persist the crossing before anything below can fail: the write that
    // closes this wake lifts the stored minutes over the goal, so the edge is
    // gone by the next one.
    if BackgroundStreakRefresh.crossedGoal(trigger) {
        BackgroundStreakRefresh.markGoalCrossing(at: now, defaults: defaults)
    }
    guard BackgroundStreakRefresh.shouldRecompute(trigger) else { return nil }
    let claimed = recomputeInFlight.withLock { running -> Bool in
        guard !running else { return false }
        running = true
        return true
    }
    guard claimed else { return nil }
    defer { recomputeInFlight.withLock { $0 = false } }
    guard let history = await historyWithinDeadline(store: store) else { return nil }
    BackgroundStreakRefresh.markRecomputed(at: .now, defaults: defaults)
    BackgroundStreakRefresh.clearGoalCrossing(defaults: defaults)
    let days = StreakCalculator.current(
        history: history,
        goalMinutes: preferences.goalMinutes,
        activeDays: preferences.activeDays,
        today: .now
    )
    let readsFrom = await limitedHistoryStart(
        store: store,
        types: [MetricID.minutes.quantityType, HKWorkoutType.workoutType()]
    )
    let isAtLeast = StreakCalculator.reachesHistoryStart(
        history: history,
        goalMinutes: preferences.goalMinutes,
        activeDays: preferences.activeDays,
        today: .now,
        readsFrom: readsFrom
    )
    return (days, isAtLeast)
}

/// The streak history, given up on past `recomputeDeadline` so the wake hands
/// HealthKit its completion handler back on time. A HealthKit continuation
/// can't be interrupted: the query the deadline abandoned finishes unobserved
/// and the next wake retries.
nonisolated private func historyWithinDeadline(store: HKHealthStore) async -> [DailyMinutes]? {
    try? await Deadline.run({
        try await mergedDailyMinutes(
            store: store,
            minutesType: MetricID.minutes.quantityType,
            daysBack: StreakCalculator.historyWindowDays
        )
    }, expiringAfter: Deadline.after(.seconds(BackgroundStreakRefresh.recomputeDeadline)))
}
