import Foundation

/// The day's minutes goal as the end of an outing tells it (#1212): « 44 / 30
/// min d'activité, dont 32 min pour cette sortie », or the minutes still to
/// go, with the streak the outing keeps.
nonisolated public struct FinishedOutingGoal: Equatable, Sendable {
    /// The day's minutes before the outing started, its goal and the streak
    /// then, as the home showed them.
    public struct Day: Equatable, Sendable {
        public var minutes: Int
        public var goal: Int
        public var streak: Int

        public init(minutes: Int, goal: Int, streak: Int) {
            self.minutes = minutes
            self.goal = goal
            self.streak = streak
        }
    }

    public let day: Day
    /// Whole minutes of the outing.
    public let outingMinutes: Int

    public init(day: Day, outingElapsed: TimeInterval) {
        self.day = day
        self.outingMinutes = max(0, Int(outingElapsed / 60))
    }

    public var totalMinutes: Int { day.minutes + outingMinutes }
    public var isReached: Bool { day.goal > 0 && totalMinutes >= day.goal }
    public var minutesLeft: Int { max(0, day.goal - totalMinutes) }
    public var progress: Double { day.goal > 0 ? Double(totalMinutes) / Double(day.goal) : 0 }

    /// The streak counts today once its goal is reached: one more when this
    /// outing reached it.
    public var streak: Int {
        isReached && day.minutes < day.goal ? day.streak + 1 : day.streak
    }
}
