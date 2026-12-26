import FouleeDomain
import Foundation
import Testing

/// The leg under way on the watch, replaced whole at a change of sport.
@Suite("Leg in flight")
struct LegInFlightTests {
    private let base = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func at(_ seconds: TimeInterval) -> Date { base.addingTimeInterval(seconds) }

    /// A walk that has measured, paced and paused.
    private func measuredWalk() -> LegInFlight {
        var leg = LegInFlight(.walking, startedAt: base)
        leg.totals = WatchActivityTotals(elapsed: 290, steps: 400, distanceMeters: 320, activeCalories: 18)
        leg.averageHeartRate = 104
        for second in stride(from: 0.0, through: 60, by: 5) {
            leg.pace.record(MovementSample(date: at(second), distanceMeters: second * 1.5))
        }
        leg.clock.pause(at: at(100))
        leg.clock.resume(at: at(110))
        return leg
    }

    @Test("A new leg starts with nothing measured and a clock at its start")
    func fresh() {
        let leg = LegInFlight(.running, startedAt: base)
        #expect(leg.totals == .zero)
        #expect(leg.averageHeartRate == nil)
        #expect(leg.clock == SessionClock(startedAt: base))
        #expect(leg.pace == PaceEstimator(startingAt: base))
        #expect(leg.startedAt == base)
    }

    @Test("The leg as a segment carries its figures, its pauses and no end while it runs")
    func segment() {
        var leg = measuredWalk()
        leg.clock.pause(at: at(200))
        let segment = leg.segment(endingAt: nil)
        #expect(segment.id == leg.id)
        #expect(segment.activity == .walking)
        #expect(segment.start == base)
        #expect(segment.end == nil)
        #expect(segment.steps == 400)
        #expect(segment.distanceMeters == 320)
        #expect(segment.activeCalories == 18)
        #expect(segment.pausedDuration == 10)
        #expect(segment.pausedSince == at(200))
        #expect(segment.averageHeartRate == 104)
        #expect(leg.segment(endingAt: at(300)).end == at(300))
    }

    @Test("A change of sport starts the next leg from nothing: counters, heart rate, pace, identity")
    func changeResetsEverything() {
        let walk = measuredWalk()
        #expect(walk.pace.pace(at: at(60)) != nil)
        let change = walk.changed(to: .running, at: at(300), pausedBefore: walk.clock.pausedDuration)

        var fresh = LegInFlight(.running, startedAt: at(300), id: change.next.id)
        fresh.index = 1
        #expect(change.next == fresh)
        #expect(change.next.id != walk.id)
        #expect(change.next.activity == .running)
        #expect(change.next.totals == .zero)
        #expect(change.next.averageHeartRate == nil)
        #expect(change.next.pace.pace(at: at(300)) == nil)
        #expect(change.next.clock == SessionClock(startedAt: at(300)))
    }

    @Test("Each change of sport moves one place on in the outing, from wherever the leg stood")
    func indexFollowsTheLeg() {
        var third = measuredWalk()
        third.index = 2
        let change = third.changed(to: .running, at: at(300), pausedBefore: 0)
        #expect(change.next.index == 3)
        #expect(change.next.changed(to: .walking, at: at(400), pausedBefore: 0).next.index == 4)
    }

    @Test("The closed leg keeps its figures, ends at the boundary and counts once")
    func closedLeg() {
        let walk = measuredWalk()
        let change = walk.changed(to: .running, at: at(300), pausedBefore: 10)
        #expect(change.closed.id == walk.id)
        #expect(change.closed.activity == .walking)
        #expect(change.closed.end == at(300))
        #expect(change.closed.steps == 400)
        #expect(change.closed.pausedDuration == 10)
        #expect(change.closed.pausedSince == nil)
        #expect(change.closed.elapsed(at: at(900)) == 290)

        // The outing's time is the closed leg's plus the new one's, never
        // the closed leg twice (#1357).
        let legs = [change.closed, change.next.segment(endingAt: nil)]
        #expect(WatchActivityTotals.of(legs, at: at(330)).elapsed == 320)
    }

    @Test("A pause that lands while the change is written belongs to the next leg")
    func pauseDuringTheChange() {
        var walk = measuredWalk()
        let pausedBefore = walk.clock.pausedDuration
        // The boundary is back-dated to 300; the pause lands at 320, before
        // the leg is written.
        walk.clock.pause(at: at(320))
        let change = walk.changed(to: .running, at: at(300), pausedBefore: pausedBefore)

        #expect(change.closed.pausedDuration == 10)
        #expect(change.closed.pausedSince == nil)
        #expect(change.next.clock.isPaused)
        #expect(change.next.clock.pausedSince == at(320))
        #expect(change.next.clock.elapsed(at: at(600)) == 20)
    }

    @Test("A pause that landed and ended during the change is time the next leg leaves out")
    func pauseAndResumeDuringTheChange() {
        var walk = measuredWalk()
        let pausedBefore = walk.clock.pausedDuration
        walk.clock.pause(at: at(320))
        walk.clock.resume(at: at(350))
        let change = walk.changed(to: .running, at: at(300), pausedBefore: pausedBefore)

        #expect(change.closed.pausedDuration == 10)
        #expect(change.next.clock.pausedDuration == 30)
        #expect(!change.next.clock.isPaused)
    }
}
