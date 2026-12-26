import Testing
@testable import FouleeDomain

@Suite struct HydrationMathTests {
    @Test func progressClampsToOne() {
        #expect(HydrationMath.progress(intakeML: 1_000, goalML: 2_000) == 0.5)
        #expect(HydrationMath.progress(intakeML: 3_000, goalML: 2_000) == 1)
        #expect(HydrationMath.progress(intakeML: 0, goalML: 2_000) == 0)
    }

    @Test func progressGuardsZeroGoal() {
        #expect(HydrationMath.progress(intakeML: 1_000, goalML: 0) == 0)
    }

    @Test func reachedGoal() {
        #expect(HydrationMath.reachedGoal(intakeML: 2_000, goalML: 2_000))
        #expect(HydrationMath.reachedGoal(intakeML: 2_500, goalML: 2_000))
        #expect(!HydrationMath.reachedGoal(intakeML: 1_999, goalML: 2_000))
        #expect(!HydrationMath.reachedGoal(intakeML: 500, goalML: 0))
    }

    // MARK: - Glass row (#353)

    @Test func glassRowHasOneGlassPerServing() {
        let fills = HydrationMath.glassFills(intakeML: 875, goalML: 2_000, glassML: 250)
        #expect(fills == [1, 1, 1, 0.5, 0, 0, 0, 0])
    }

    @Test func glassRowRoundsAnUnevenGoalUp() {
        // 2 L in 300 ml glasses: seven glasses sharing the goal.
        #expect(HydrationMath.glassFills(intakeML: 0, goalML: 2_000, glassML: 300).count == 7)
    }

    @Test func glassRowNeverOverflowsTheCard() {
        let fills = HydrationMath.glassFills(intakeML: 2_000, goalML: 4_000, glassML: 200)
        #expect(fills.count == HydrationMath.maxGlasses)
        #expect(fills == [1, 1, 1, 1, 1, 0, 0, 0, 0, 0])
    }

    @Test func glassRowPastTheGoalIsFull() {
        #expect(HydrationMath.glassFills(intakeML: 2_600, goalML: 2_000, glassML: 250).allSatisfy { $0 == 1 })
    }

    @Test func glassRowWithoutGoalIsEmpty() {
        #expect(HydrationMath.glassFills(intakeML: 500, goalML: 0, glassML: 250).isEmpty)
        #expect(HydrationMath.glassFills(intakeML: 500, goalML: 2_000, glassML: 0).isEmpty)
    }

    // MARK: - Glass size (#1596)

    @Test("330 ml, a can, is one of the sizes, both ways")
    func canIsASize() {
        #expect(HydrationMath.glassSize(after: 300, increasing: true, units: .metric) == 330)
        #expect(HydrationMath.glassSize(after: 330, increasing: true, units: .metric) == 350)
        #expect(HydrationMath.glassSize(after: 350, increasing: false, units: .metric) == 330)
        #expect(HydrationMath.glassSize(after: 330, increasing: false, units: .metric) == 300)
    }

    @Test("A press moves the glass by 50 ml and stops at the ends of the range")
    func glassSizeSteps() {
        #expect(HydrationMath.glassSize(after: 250, increasing: true) == 300)
        #expect(HydrationMath.glassSize(after: 250, increasing: false) == 200)
        #expect(HydrationMath.glassSize(after: 500, increasing: true) == nil)
        #expect(HydrationMath.glassSize(after: 50, increasing: false) == nil)
    }

    @Test("A size not offered lands on the nearest one in the direction pressed")
    func glassSizeSnaps() {
        #expect(HydrationMath.glassSize(after: 270, increasing: true) == 300)
        #expect(HydrationMath.glassSize(after: 270, increasing: false) == 250)
        #expect(HydrationMath.glassSize(after: 20, increasing: false) == 50)
        #expect(HydrationMath.glassSize(after: 510, increasing: true) == 500)
    }
}
