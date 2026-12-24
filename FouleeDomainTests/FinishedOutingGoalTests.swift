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
}
