import Foundation
import FouleeDomain
import Testing

struct FinishedOutingGoalTests {
    @Test func reachedByTheOutingAddsTodayToTheStreak() {
        let goal = FinishedOutingGoal(day: .init(minutes: 12, goal: 30, streak: 12), outingElapsed: 32 * 60 + 14)
        #expect(goal.outingMinutes == 32)
        #expect(goal.totalMinutes == 44)
        #expect(goal.isReached)
        #expect(goal.minutesLeft == 0)
        #expect(goal.streak == 13)
    }

    @Test func alreadyReachedKeepsTheStreak() {
        let goal = FinishedOutingGoal(day: .init(minutes: 35, goal: 30, streak: 13), outingElapsed: 600)
        #expect(goal.isReached)
        #expect(goal.streak == 13)
    }

    /// Monday to Friday active, an outing on Saturday: the home keeps the
    /// streak at 5, and so does the end of the outing.
    @Test func reachedOnARestDayKeepsTheStreak() {
        let goal = FinishedOutingGoal(day: .init(minutes: 0, goal: 30, streak: 5, isPlanned: false), outingElapsed: 40 * 60)
        #expect(goal.isReached)
        #expect(goal.streak == 5)
    }

    @Test func shortOfTheGoalSaysWhatIsLeft() {
        let goal = FinishedOutingGoal(day: .init(minutes: 0, goal: 30, streak: 4), outingElapsed: 21 * 60)
        #expect(!goal.isReached)
        #expect(goal.minutesLeft == 9)
        #expect(goal.progress == 0.7)
        #expect(goal.streak == 4)
    }

    /// The live ring (#1311): 20 minutes already made out of 30, the outing
    /// starts 10 minutes from the goal.
    @Test func theDayAlreadyMadeCountsFromTheStart() {
        let start = FinishedOutingGoal(day: .init(minutes: 20, goal: 30, streak: 2), outingElapsed: 0)
        #expect(start.minutesLeft == 10)
        #expect(abs(start.progress - 2.0 / 3.0) < 0.000_1)
        let halfway = FinishedOutingGoal(day: .init(minutes: 20, goal: 30, streak: 2), outingElapsed: 5 * 60 + 30)
        #expect(halfway.minutesLeft == 5)
        #expect(abs(halfway.progress - 25.5 / 30) < 0.000_1)
    }

    @Test func noGoalIsNeverReached() {
        let goal = FinishedOutingGoal(day: .init(minutes: 10, goal: 0, streak: 0), outingElapsed: 600)
        #expect(!goal.isReached)
        #expect(goal.progress == 0)
    }

    // MARK: - Across midnight (#1724)

    private var gmt: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    /// An outing that starts `before` minutes before a midnight and ends
    /// `after` minutes after it.
    private func acrossMidnight(
        _ day: FinishedOutingGoal.Day,
        before: Double,
        after: Double,
        elapsed: Double? = nil
    ) -> FinishedOutingGoal {
        let midnight = Date(timeIntervalSince1970: 1_716_854_400)
        return FinishedOutingGoal(
            day: day,
            outingElapsed: (elapsed ?? before + after) * 60,
            from: midnight.addingTimeInterval(-before * 60),
            to: midnight.addingTimeInterval(after * 60),
            calendar: gmt
        )
    }

    /// 23:40 to 00:30: 20 minutes close the first day at 32 out of 30, and
    /// the day told is the second, which the 30 minutes after midnight reach.
    @Test func anOutingAcrossMidnightIsToldForTheDayItEndsOn() {
        let goal = acrossMidnight(.init(minutes: 12, goal: 30, streak: 12), before: 20, after: 30)
        #expect(goal.outingMinutes == 30)
        #expect(goal.totalMinutes == 30)
        #expect(goal.isReached)
        #expect(goal.streak == 14)
    }

    @Test func anActiveDayLeftShortAtMidnightBreaksTheStreak() {
        let goal = acrossMidnight(.init(minutes: 0, goal: 30, streak: 12), before: 10, after: 10)
        #expect(goal.totalMinutes == 10)
        #expect(goal.minutesLeft == 20)
        #expect(goal.streak == 0)
    }

    @Test func aRestDayOnEitherSideOfMidnightLeavesTheStreak() {
        let fromARestDay = acrossMidnight(.init(minutes: 0, goal: 30, streak: 5, isPlanned: false), before: 10, after: 40)
        #expect(fromARestDay.streak == 6)
        let intoARestDay = acrossMidnight(
            .init(minutes: 12, goal: 30, streak: 12, isNextDayPlanned: false), before: 20, after: 30
        )
        #expect(intoARestDay.isReached)
        #expect(intoARestDay.streak == 13)
    }

    /// 23:00 to 00:40 with half an hour of pauses: the second day is given
    /// its share of the 70 minutes, as the day's count gives it.
    @Test func aPausedOutingIsCutAtTheRealMidnight() {
        let goal = acrossMidnight(.init(minutes: 0, goal: 30, streak: 3), before: 60, after: 40, elapsed: 70)
        #expect(goal.outingMinutes == 28)
        #expect(goal.streak == 4)
    }

    @Test func anOutingOfOneDayIsToldAsBefore() {
        let day = FinishedOutingGoal.Day(minutes: 12, goal: 30, streak: 12)
        let noon = Date(timeIntervalSince1970: 1_716_854_400 + 12 * 3_600)
        let goal = FinishedOutingGoal(day: day, outingElapsed: 1_934, from: noon, to: noon.addingTimeInterval(1_934), calendar: gmt)
        #expect(goal == FinishedOutingGoal(day: day, outingElapsed: 1_934))
    }
}
