import FouleeDomain
import Foundation
import Testing

/// An interval plan under way on the wrist, dated on the clock (#880).
@Suite("Interval run")
struct IntervalRunTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let plan = IntervalPlan(work: .time(60), recovery: .distance(meters: 200), repeats: 2)

    private func run() -> IntervalRun {
        IntervalRun(progress: IntervalProgress(plan: plan), stepStartedAt: start)
    }

    @Test("A step whose goal is met hands over where the goal was met, and is recorded")
    func advance() throws {
        var run = run()
        // Seen 5 s late: the recovery began at 60 s of active time.
        let advanced = run.advance(at: start.addingTimeInterval(65), elapsed: 65, distance: 150, measuresDistance: true)
        let finished = try #require(advanced)
        #expect(finished == DateInterval(start: start, end: start.addingTimeInterval(60)))
        #expect(run.stepStartedAt == start.addingTimeInterval(60))
        #expect(run.progress.currentStep?.kind == .recovery)
        let record = try #require(run.done.first)
        #expect(record.kind == .work)
        #expect(record.end == start.addingTimeInterval(60))
        #expect(record.distanceMeters == 150)
    }

    @Test("A step still under way changes nothing")
    func notYet() {
        var run = run()
        let advanced = run.advance(at: start.addingTimeInterval(30), elapsed: 30, distance: 80, measuresDistance: true)
        #expect(advanced == nil)
        #expect(run == self.run())
    }

    @Test("« Suivant » ends the step now, with the distance it covered")
    func skip() throws {
        var run = run()
        let now = start.addingTimeInterval(20)
        let interval = run.skip(at: now, elapsed: 20, distance: 70, measuresDistance: true)
        #expect(interval == DateInterval(start: start, end: now))
        #expect(run.stepStartedAt == now)
        #expect(run.progress.currentStep?.kind == .recovery)
        #expect(try #require(run.done.first).distanceMeters == 70)
    }

    @Test("A sport without distance records none")
    func noDistance() throws {
        var run = run()
        _ = run.skip(at: start.addingTimeInterval(20), elapsed: 20, distance: 70, measuresDistance: false)
        #expect(try #require(run.done.first).distanceMeters == nil)
    }

    @Test("A timed step gives its end, except while paused")
    func status() {
        let now = start.addingTimeInterval(15)
        let running = run().status(at: now, elapsed: 15, distance: 0, isPaused: false)
        #expect(running.endsAt == now.addingTimeInterval(45))
        #expect(running.repeats == 2)
        #expect(running.effortsDone == 0)
        #expect(run().status(at: now, elapsed: 15, distance: 0, isPaused: true).endsAt == nil)
    }
}
