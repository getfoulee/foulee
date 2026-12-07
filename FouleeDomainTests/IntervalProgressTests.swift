import FouleeDomain
import Foundation
import Testing

/// Custom intervals, as Garmin's « Intervalles » button builds them (#879).
@Suite("Interval plans")
struct IntervalProgressTests {
    private let track = IntervalPlan(
        warmUp: .time(600),
        work: .distance(meters: 400),
        recovery: .time(90),
        repeats: 3,
        coolDown: .open
    )

    @Test("Steps follow the plan, with no recovery after the last effort")
    func steps() {
        let kinds = track.steps.map(\.kind)
        #expect(kinds == [.warmUp, .work, .recovery, .work, .recovery, .work, .coolDown])
        #expect(track.steps.map(\.repetition) == [nil, 1, 1, 2, 2, 3, nil])
    }

    @Test("A plan without recovery chains its efforts")
    func noRecovery() {
        let circuit = IntervalPlan(work: .time(40), recovery: nil, repeats: 2)
        #expect(circuit.steps.map(\.kind) == [.work, .work])
    }

    @Test("Repeats stay within 1 and 99")
    func repeats() {
        #expect(IntervalPlan(work: .open, recovery: nil, repeats: 0).repeats == 1)
        #expect(IntervalPlan(work: .open, recovery: nil, repeats: 500).repeats == 99)
    }

    @Test("A distance goal is only allowed to a sport that measures one")
    func allowed() {
        #expect(track.isAllowed(for: SportID.running.descriptor))
        #expect(!track.isAllowed(for: SportID.strength.descriptor))
        let circuit = IntervalPlan(work: .time(40), recovery: .time(20), repeats: 8)
        #expect(circuit.isAllowed(for: SportID.strength.descriptor))
    }

    @Test("A time step counts down the active time and ends at its goal")
    func timeStep() throws {
        var progress = IntervalProgress(plan: track)
        #expect(progress.remaining(elapsed: 250, distance: 700) == .time(350))

        let began = progress.advance(elapsed: 605, distance: 1_500)
        #expect(began.map(\.kind) == [.work])
        // The effort started at 600 s, where the warm-up ended.
        #expect(progress.stepStartElapsed == 600)
        #expect(progress.remaining(elapsed: 605, distance: 1_500) == .distance(meters: 400))
    }

    @Test("A distance step ends where its distance was reached")
    func distanceStep() {
        var progress = IntervalProgress(plan: track)
        progress.advance(elapsed: 600, distance: 1_500)
        #expect(progress.advance(elapsed: 680, distance: 1_850).isEmpty)

        let began = progress.advance(elapsed: 690, distance: 1_910)
        #expect(began.map(\.kind) == [.recovery])
        #expect(progress.stepStartDistance == 1_900)
        #expect(progress.currentStep?.repetition == 1)
    }

    @Test("A long gap skips every step it overshot")
    func overshoot() {
        let circuit = IntervalPlan(work: .time(40), recovery: .time(20), repeats: 2)
        var progress = IntervalProgress(plan: circuit)
        let began = progress.advance(elapsed: 70, distance: 0)
        #expect(began.map(\.kind) == [.recovery, .work])
        #expect(progress.remaining(elapsed: 70, distance: 0) == .time(30))
    }

    @Test("An open step waits for « Suivant »")
    func openStep() {
        let plan = IntervalPlan(work: .open, recovery: .time(60), repeats: 2)
        var progress = IntervalProgress(plan: plan)
        #expect(progress.advance(elapsed: 10_000, distance: 0).isEmpty)
        #expect(progress.remaining(elapsed: 10_000, distance: 0) == .open)

        let next = progress.skip(elapsed: 300, distance: 0)
        #expect(next?.kind == .recovery)
        #expect(progress.remaining(elapsed: 330, distance: 0) == .time(30))
    }

    @Test("The plan ends, and the session carries on as a free one")
    func finishes() {
        let plan = IntervalPlan(work: .time(30), recovery: nil, repeats: 1)
        var progress = IntervalProgress(plan: plan)
        #expect(progress.advance(elapsed: 30, distance: 0).isEmpty)
        #expect(progress.isFinished)
        #expect(progress.remaining(elapsed: 40, distance: 0) == nil)
        #expect(progress.skip(elapsed: 40, distance: 0) == nil)
    }

    @Test("A plan resumes at its step after a relaunch")
    func roundTrip() throws {
        var progress = IntervalProgress(plan: track)
        progress.advance(elapsed: 600, distance: 1_500)
        let data = try JSONEncoder().encode(progress)
        let decoded = try JSONDecoder().decode(IntervalProgress.self, from: data)
        #expect(decoded == progress)
        #expect(decoded.plan.version == IntervalPlan.currentVersion)
    }
}
