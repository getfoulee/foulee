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
        /// The same for the day after: an outing that ends past midnight is
        /// told for that day.
        public var isNextDayPlanned: Bool

        public init(minutes: Int, goal: Int, streak: Int, isPlanned: Bool = true, isNextDayPlanned: Bool = true) {
            self.minutes = minutes
            self.goal = goal
            self.streak = streak
            self.isPlanned = isPlanned
            self.isNextDayPlanned = isNextDayPlanned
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

    /// The goal of the day an outing from `start` to `end` ends on (#1724).
    ///
    /// An outing that crosses midnight is cut there, as `ActiveMinutes` cuts
    /// a session: the day it began on keeps the clock before midnight, and
    /// the day told is the one it ends on. That day began during the outing,
    /// so it has no minutes before it, and it starts from the streak the
    /// first day ends with: one more when the part before midnight reached
    /// its goal, none when an active day ended short of it.
    public init(day: Day, outingElapsed: TimeInterval, from start: Date, to end: Date, calendar: Calendar = .current) {
        let midnight = calendar.startOfDay(for: end)
        guard start < midnight else {
            self.init(day: day, outingElapsed: outingElapsed)
            return
        }
        let elapsed = max(0, outingElapsed)
        let outing = ActiveMinutes.WorkoutInterval(start: start, duration: elapsed, end: end)
        let sinceMidnight = min(elapsed, ActiveMinutes.secondsByBucket([outing], of: .day, calendar: calendar)[midnight] ?? 0)
        let firstDay = FinishedOutingGoal(day: day, outingElapsed: elapsed - sinceMidnight)
        let isBroken = day.isPlanned && day.goal > 0 && !firstDay.isReached
        self.init(
            day: Day(minutes: 0, goal: day.goal, streak: isBroken ? 0 : firstDay.streak, isPlanned: day.isNextDayPlanned),
            outingElapsed: sinceMidnight
        )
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
