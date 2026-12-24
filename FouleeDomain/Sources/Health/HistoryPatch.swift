import Foundation

/// A history read once and kept current by reading its last days again
/// (#740, #1583).
///
/// While the home is on screen, what Santé receives is today's: a batch of
/// steps, a session that just ended. Reading the whole history again at each
/// of them reads a year to change one day. The last `days` are read instead,
/// and laid over the history held: today, and yesterday for a session that
/// crossed midnight or a watch that syncs its evening late.
///
/// Laid over a history read earlier the same day, the result is what a whole
/// read would return, as long as nothing older than yesterday changed. The
/// history held is only valid for the day it was read on: on another day,
/// everything is read again.
nonisolated public enum HistoryPatch {
    /// The days read again: today and yesterday.
    public static let days = 2

    /// The days read again at `now`, from yesterday's start to tomorrow's.
    public static func window(endingOn now: Date, calendar: Calendar) -> Range<Date>? {
        calendar.recentDays(days, endingOn: now)
    }

    /// `history` with its last days replaced by `recent`, oldest first as a
    /// whole read returns them.
    public static func minutes(
        _ history: [DailyMinutes],
        recent: [DailyMinutes],
        endingOn now: Date,
        calendar: Calendar
    ) -> [DailyMinutes] {
        guard let window = window(endingOn: now, calendar: calendar) else { return history }
        return history.filter { $0.date < window.lowerBound } + recent
    }

    /// `workouts` with the sessions started in the last days replaced by
    /// `recent`, newest first as a whole read returns them.
    public static func workouts(
        _ workouts: [WorkoutSummary],
        recent: [WorkoutSummary],
        endingOn now: Date,
        calendar: Calendar
    ) -> [WorkoutSummary] {
        guard let window = window(endingOn: now, calendar: calendar) else { return workouts }
        return recent + workouts.filter { $0.startedAt < window.lowerBound }
    }
}

nonisolated public extension Recap.Inputs {
    /// What a recap is made of, kept current without reading it all again:
    /// `minutes` is the history as it now stands and `recentWorkouts` the
    /// sessions of the last `HistoryPatch.days`. The steps, the distance and
    /// the calories keep the totals last read: only the Bilan shows them, and
    /// it reads its own.
    func patched(
        minutes: [DailyMinutes],
        recentWorkouts: [WorkoutSummary],
        at now: Date,
        calendar: Calendar
    ) -> Recap.Inputs {
        var inputs = self
        inputs.minutes = minutes
        inputs.workouts = HistoryPatch.workouts(workouts, recent: recentWorkouts, endingOn: now, calendar: calendar)
        return inputs
    }
}
