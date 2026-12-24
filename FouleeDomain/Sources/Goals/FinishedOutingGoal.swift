import Foundation

/// The day's minutes goal as the end of an outing tells it (#1212): « 44 / 30
/// min d'activité, dont 32 min pour cette sortie », or the minutes still to
/// go, with the streak the outing keeps. The live ring counts the same way
/// during the outing (#1311): the minutes already made today come first.
nonisolated public struct FinishedOutingGoal: Equatable, Sendable {
    /// The day's minutes before the outing started, its goal and the streak
    /// then, as the home showed them.
    public struct Day: Equatable, Sendable {
        public var minutes: Int
        public var goal: Int
        public var streak: Int
        /// Whether the day is one of the wearer's active days: a rest day
        /// never adds to the streak (`StreakCalculator`).
        public var isPlanned: Bool

        public init(minutes: Int, goal: Int, streak: Int, isPlanned: Bool = true) {
            self.minutes = minutes
            self.goal = goal
            self.streak = streak
            self.isPlanned = isPlanned
        }
    }

    public let day: Day
    /// Whole minutes of the outing.
    public let outingMinutes: Int
    /// The outing so far, to the second: the live ring fills smoothly.
    private let outingElapsed: TimeInterval

    public init(day: Day, outingElapsed: TimeInterval) {
        self.day = day
        self.outingElapsed = max(0, outingElapsed)
        self.outingMinutes = max(0, Int(outingElapsed / 60))
    }

    public var totalMinutes: Int { day.minutes + outingMinutes }
    public var isReached: Bool { day.goal > 0 && totalMinutes >= day.goal }
    public var minutesLeft: Int { max(0, day.goal - totalMinutes) }
    public var progress: Double {
        day.goal > 0 ? (Double(day.minutes * 60) + outingElapsed) / Double(day.goal * 60) : 0
    }

    /// The streak counts an active day once its goal is reached: one more
    /// when this outing reached it. A rest day leaves it as it was.
    public var streak: Int {
        day.isPlanned && isReached && day.minutes < day.goal ? day.streak + 1 : day.streak
    }
}
