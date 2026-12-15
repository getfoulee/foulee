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

    @Test func shortOfTheGoalSaysWhatIsLeft() {
        let goal = FinishedOutingGoal(day: .init(minutes: 0, goal: 30, streak: 4), outingElapsed: 21 * 60)
        #expect(!goal.isReached)
        #expect(goal.minutesLeft == 9)
        #expect(goal.progress == 0.7)
        #expect(goal.streak == 4)
    }

    @Test func noGoalIsNeverReached() {
        let goal = FinishedOutingGoal(day: .init(minutes: 10, goal: 0, streak: 0), outingElapsed: 600)
        #expect(!goal.isReached)
        #expect(goal.progress == 0)
    }
}
