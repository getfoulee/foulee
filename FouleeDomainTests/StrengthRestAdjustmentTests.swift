import FouleeDomain
import Foundation
import Testing

/// A rest lengthened, shortened or skipped while it runs (#1362).
@Suite("Strength rest adjustment")
struct StrengthRestAdjustmentTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func at(_ seconds: TimeInterval) -> Date {
        start.addingTimeInterval(seconds)
    }

    /// A set from 0 to 40 s, then a rest of 90 s: until 130 s.
    private func resting() -> StrengthSetTracker {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: RestDuration(seconds: 90))
        tracker.rest(RestDuration(seconds: 90))
        return tracker
    }

    @Test("« +15 s » moves the end of the rest and returns its new length")
    func lengthen() throws {
        var tracker = resting()
        let adjusted = tracker.adjustRest(by: 15, at: at(60))
        let rest = try #require(adjusted)
        #expect(rest == RestDuration(seconds: 105))
        #expect(tracker.phase == .rest(since: at(40), until: at(145)))
    }

    @Test("« −15 s » brings the end closer")
    func shorten() throws {
        var tracker = resting()
        let adjusted = tracker.adjustRest(by: -15, at: at(60))
        let rest = try #require(adjusted)
        #expect(rest == RestDuration(seconds: 75))
        #expect(tracker.phase == .rest(since: at(40), until: at(115)))
    }

    @Test("« −15 s » at or below zero ends the rest, and no set starts")
    func shortenToZero() {
        var tracker = resting()
        let ended = tracker.adjustRest(by: -15, at: at(115))
        #expect(ended == nil)
        #expect(tracker.phase == .ready(since: at(115)))

        var later = resting()
        let endedLater = later.adjustRest(by: -15, at: at(125))
        #expect(endedLater == nil)
        #expect(later.phase == .ready(since: at(125)), "the wait counts from the tap, not before it")
    }

    @Test("A rest never goes past ten minutes after the set")
    func longest() {
        var tracker = resting()
        for _ in 0..<60 { tracker.adjustRest(by: 15, at: at(60)) }
        #expect(tracker.phase == .rest(since: at(40), until: at(640)))
        let capped = tracker.adjustRest(by: 15, at: at(60))
        #expect(capped == RestDuration(seconds: 600))
    }

    @Test("Outside a rest, or once it is over, nothing moves")
    func outsideARest() {
        var waiting = StrengthSetTracker(start: start)
        let notResting = waiting.adjustRest(by: 15, at: at(10))
        #expect(notResting == nil)
        #expect(waiting.phase == .ready(since: start))

        var over = resting()
        let afterEnd = over.adjustRest(by: 15, at: at(130))
        #expect(afterEnd == nil)
        #expect(over.phase == .rest(since: at(40), until: at(130)))
    }

    @Test("« Passer » ends the rest now and waits for the next set")
    func skip() {
        var tracker = resting()
        tracker.endRest(at: at(70))
        #expect(tracker.phase == .ready(since: at(70)))
    }

    @Test("A rest ended after its countdown waits from the countdown's end")
    func endAfterCountdown() {
        var tracker = resting()
        tracker.endRest(at: at(132))
        #expect(tracker.phase == .ready(since: at(130)))
    }

    @Test("Ending a rest outside one changes nothing")
    func endOutsideARest() {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: at(5))
        tracker.endRest(at: at(10))
        #expect(tracker.phase == .effort(since: at(5)))
    }

    @Test("The rests on offer list an adjusted rest among the presets, in order")
    func choices() {
        #expect(RestDuration.choices(including: RestDuration(seconds: 90)) == RestDuration.presets)
        let seconds = RestDuration.choices(including: RestDuration(seconds: 105)).map(\.seconds)
        #expect(seconds == [60, 90, 105, 120, 180])
    }

    @Test("The heart rate's drop counts from the end of the set, even after « +15 s »")
    func recoveryAfterAdjustment() {
        var metrics = WatchWorkoutMetrics(elapsed: 900, steps: 0, distanceMeters: 0, activeCalories: 120, heartRate: 104)
        // The set ended 30 s ago, then the rest of 90 s was lengthened by 15 s.
        metrics.strength = StrengthStatus(
            sets: 2,
            restUntil: at(75),
            restSince: at(-30),
            rest: RestDuration(seconds: 90)
        )
        metrics.heartRateTrace = [
            HeartRateReading(date: at(-36), bpm: 132),
            HeartRateReading(date: at(-20), bpm: 140),
            HeartRateReading(date: at(-6), bpm: 118)
        ]
        #expect(metrics.restRecovery == 28)
    }
}
