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
) async -> BackgroundStreak? {
    let preferences = PreferencesSnapshot(defaults: defaults)
    let trigger = BackgroundStreakRefresh.Trigger(
        storedDay: measure.storedDay,
        storedMinutes: measure.storedMinutes,
        todayMinutes: measure.todayMinutes,
        goalMinutes: preferences.minutesGoal,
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
    // Worked out, not stored: the settings are the app's to write.
    let pauses = preferences.streakPauses.settled(history: history, goalMinutes: preferences.minutesGoal, today: now)
    let paused = pauses.days()
    let days = StreakCalculator.current(
        history: history,
        goalMinutes: preferences.minutesGoal,
        activeDays: preferences.activeDays,
        paused: paused,
        today: now
    )
    let isAtLeast = StreakCalculator.reachesHistoryStart(
        history: history,
        goalMinutes: preferences.minutesGoal,
        activeDays: preferences.activeDays,
        paused: paused,
        today: now,
        readsFrom: await reads.historyStart()
    )
    return BackgroundStreak(days: days, isAtLeast: isAtLeast, pause: pauses.current(at: now))
}

/// The streak a wake counted, and the pause that freezes it (#753).
nonisolated struct BackgroundStreak: Sendable {
    var days: Int
    var isAtLeast: Bool
    var pause: StreakPause?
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
