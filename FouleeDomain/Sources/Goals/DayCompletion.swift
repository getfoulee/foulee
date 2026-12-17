import Foundation

/// What the home's top card says of a day whose activity goal is reached
/// (#1305): « Sortie terminée » only when a session was recorded that day.
/// Thirty minutes of housework counted by a watch reach the goal too, and
/// then the card says « Objectif atteint » rather than claim an outing.
nonisolated public enum DayCompletion: Equatable, Sendable {
    /// The goal is not reached yet.
    case pending
    /// The goal is reached without a session recorded today.
    case goalReached
    /// The goal is reached and a session was recorded today: `isOuting` when
    /// one of them was outdoors, « sortie », otherwise a « séance » (a gym, a
    /// pool, yoga).
    case recorded(isOuting: Bool)

    /// `workouts` are the recorded sessions, any day; only those that started
    /// or ended on `now`'s day count.
    public init(goalReached: Bool, workouts: [WorkoutSummary], now: Date, calendar: Calendar = .current) {
        guard goalReached else {
            self = .pending
            return
        }
        let today = workouts.filter {
            calendar.isDate($0.startedAt, inSameDayAs: now) || calendar.isDate($0.endedAt, inSameDayAs: now)
        }
        guard !today.isEmpty else {
            self = .goalReached
            return
        }
        self = .recorded(isOuting: today.contains { $0.activity.sport?.descriptor.isOuting ?? false })
    }
}
