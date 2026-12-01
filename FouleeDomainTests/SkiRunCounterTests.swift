import FouleeDomain
import Testing

/// Runs down the slope, from the barometer's climb and descent (#755).
@Suite("Ski runs")
struct SkiRunCounterTests {
    /// Feed the counter a profile of moves: negative goes down, positive up,
    /// in metres, three at a time as the barometer reports them.
    private func runs(_ moves: [Double]) -> Int {
        var counter = SkiRunCounter()
        var total = Elevation.zero
        for move in moves {
            let steps = max(1, Int((abs(move) / 3).rounded(.up)))
            for _ in 0..<steps {
                let step = move / Double(steps)
                if step < 0 { total.descent += -step } else { total.ascent += step }
                counter.record(total)
            }
        }
        return counter.runs
    }

    @Test("Three runs and two lifts are three runs")
    func day() {
        #expect(runs([-300, 300, -250, 280, -400]) == 3)
    }

    @Test("A run counts once it reaches 30 m down, not before")
    func threshold() {
        #expect(runs([-27]) == 0)
        #expect(runs([-30]) == 1)
    }

    @Test("Bumps on the way down never split a run")
    func bumps() {
        #expect(runs([-100, 8, -100, 12, -100]) == 1)
    }

    @Test("A short climb on the piste is not a lift")
    func shortClimb() {
        #expect(runs([-200, 20, -200]) == 1)
    }

    @Test("A lift with a dip on the way up is still one lift")
    func liftWithADip() {
        #expect(runs([-200, 150, -5, 150, -200]) == 2)
    }

    @Test("Nothing down, nothing counted")
    func flat() {
        #expect(runs([]) == 0)
        #expect(runs([200]) == 0)
    }
}
