import FouleeDomain
import Foundation

/// The streak to publish with this pass's snapshot, or nil to keep the stored
/// one: either the wakes can't have changed it, or HealthKit refused to
/// answer (a locked phone must not publish a zero streak).
///
/// One deep query at a time: the passes run one after the other
/// (`MergedPasses`), and a Garmin sync that delivers a dozen workouts within
/// seconds is one pass, then the throttle.
///
/// Same history window, same merge and the same `StreakCalculator` entry point
/// as `TodaySnapshotBuilder`, so the background value can't drift from the
/// one the app shows; and the same « at least » when Santé shares only part
/// of the history (#1149).
nonisolated func recomputedBackgroundStreak(
    reads: HealthWakeReads,
    measure: BackgroundStreakMeasure,
    now: Date,
    defaults: UserDefaults
) async -> (days: Int, isAtLeast: Bool)? {
    let preferences = BackgroundStreakRefresh.preferences(defaults: defaults)
    let trigger = BackgroundStreakRefresh.Trigger(
        storedDay: measure.storedDay,
        storedMinutes: measure.storedMinutes,
        todayMinutes: measure.todayMinutes,
        goalMinutes: preferences.goalMinutes,
        wake: measure.wake,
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
    guard let history = await reads.streakHistory() else { return nil }
    BackgroundStreakRefresh.markRecomputed(at: now, defaults: defaults)
    BackgroundStreakRefresh.clearGoalCrossing(defaults: defaults)
    let days = StreakCalculator.current(
        history: history,
        goalMinutes: preferences.goalMinutes,
        activeDays: preferences.activeDays,
        today: now
    )
    let isAtLeast = StreakCalculator.reachesHistoryStart(
        history: history,
        goalMinutes: preferences.goalMinutes,
        activeDays: preferences.activeDays,
        today: now,
        readsFrom: await reads.historyStart()
    )
    return (days, isAtLeast)
}

/// What a pass knows of today when it asks whether the streak moved.
nonisolated struct BackgroundStreakMeasure: Sendable {
    /// Day stamp of the stored snapshot.
    var storedDay: Date?
    /// Today's minutes as the last wake measured them, Santé's alone.
    var storedMinutes: Int
    /// Today's minutes as this pass measured them, or the last measured
    /// when it did not read them.
    var todayMinutes: Int
    var wake: BackgroundStreakRefresh.Wake
}
