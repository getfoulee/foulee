import Foundation

/// Which of the day's two goals are met (issue #368) — the home's two rings.
/// Compared from one snapshot to the next, it tells the moment a ring closes,
/// which is what gets celebrated: the crossing, never the state.
nonisolated public struct DailyGoals: Equatable, Sendable {
    var steps: Bool
    var minutes: Bool

    init(steps: Bool, minutes: Bool) {
        self.steps = steps
        self.minutes = minutes
    }

    /// The day's counts against its goals. The minutes goal also counts as
    /// met once the outing is done, as the inner ring closes then.
    public init(steps: Int, stepsGoal: Int, minutes: Int, minutesGoal: Int, hasWalkedToday: Bool) {
        self.steps = stepsGoal > 0 && steps >= stepsGoal
        self.minutes = hasWalkedToday || (minutesGoal > 0 && minutes >= minutesGoal)
    }

    /// Whether going from `old` to `self` closed a ring.
    public func closesARing(since old: DailyGoals) -> Bool {
        (steps && !old.steps) || (minutes && !old.minutes)
    }
}
