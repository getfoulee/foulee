import Foundation
import Testing
@testable import FouleeDomain

/// The moment a ring closes on the home (issue #368).
@Suite("Daily goals")
struct DailyGoalsTests {
    private func goals(steps: Int = 0, minutes: Int = 0, walked: Bool = false) -> DailyGoals {
        DailyGoals(steps: steps, stepsGoal: 8_000, minutes: minutes, minutesGoal: 30, hasWalkedToday: walked)
    }

    @Test("Each goal is met at its threshold")
    func thresholds() {
        #expect(goals(steps: 7_999, minutes: 29) == DailyGoals(steps: false, minutes: false))
        #expect(goals(steps: 8_000, minutes: 30) == DailyGoals(steps: true, minutes: true))
    }

    @Test("A finished outing closes the minutes ring")
    func finishedOuting() {
        #expect(goals(minutes: 12, walked: true).minutes)
    }

    @Test("Closing either ring is celebrated")
    func crossing() {
        let none = DailyGoals(steps: false, minutes: false)
        #expect(DailyGoals(steps: true, minutes: false).closesARing(since: none))
        #expect(DailyGoals(steps: false, minutes: true).closesARing(since: none))
        #expect(DailyGoals(steps: true, minutes: true).closesARing(since: DailyGoals(steps: true, minutes: false)))
    }

    @Test("A ring already closed, or one that opens again, is not")
    func noCrossing() {
        let both = DailyGoals(steps: true, minutes: true)
        #expect(!both.closesARing(since: both))
        #expect(!DailyGoals(steps: false, minutes: true).closesARing(since: both))
    }
}

/// The fill of the goal's tracks (#1411): bounded, the figures never.
@Suite("Goal fill")
struct GoalFillTests {
    @Test("18 of 30 minutes fill 60 %, 8 250 of 8 000 steps fill the track")
    func guideFigures() throws {
        let minutes = try #require(GoalFill.fraction(value: 18, goal: 30))
        #expect(abs(minutes - 0.6) < 1e-9)
        #expect(GoalFill.fraction(value: 8_250, goal: 8_000) == 1)
    }

    @Test("Nothing, the goal itself, and a negative count")
    func bounds() {
        #expect(GoalFill.fraction(value: 0, goal: 30) == 0)
        #expect(GoalFill.fraction(value: 30, goal: 30) == 1)
        #expect(GoalFill.fraction(value: -5, goal: 30) == 0)
    }

    @Test("A goal of zero fills nothing instead of dividing by it")
    func zeroGoal() {
        #expect(GoalFill.fraction(value: 12, goal: 0) == 0)
        #expect(GoalFill.fraction(value: 12, goal: -1) == 0)
    }

    @Test("An unknown value has no fill")
    func unknown() {
        #expect(GoalFill.fraction(value: nil, goal: 30) == nil)
    }
}
