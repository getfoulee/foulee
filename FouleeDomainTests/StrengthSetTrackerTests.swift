import FouleeDomain
import Foundation
import Testing

/// Sets and rests of a strength session (#875).
@Suite("Strength sets")
struct StrengthSetTrackerTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func at(_ seconds: TimeInterval) -> Date {
        start.addingTimeInterval(seconds)
    }

    @Test("Finishing a set records it and starts the rest")
    func finishSet() throws {
        var tracker = StrengthSetTracker(start: start)
        tracker.finishSet(at: at(40), rest: RestDuration(seconds: 90))

        let set = try #require(tracker.sets.first)
        #expect(set.start == start)
        #expect(set.end == at(40))
        #expect(set.duration == 40)
        #expect(tracker.phase == .rest(since: at(40), until: at(130)))
        #expect(tracker.restRemaining(at: at(100)) == 30)
    }

    @Test("A second tap during the rest records no empty set")
    func doubleTap() {
        var tracker = StrengthSetTracker(start: start)
        tracker.finishSet(at: at(40), rest: .standard)
        tracker.finishSet(at: at(41), rest: .standard)
        #expect(tracker.sets.count == 1)
    }

    @Test("The next set starts when the rest ended, not when the watch noticed")
    func advance() {
        var tracker = StrengthSetTracker(start: start)
        tracker.finishSet(at: at(40), rest: RestDuration(seconds: 60))

        #expect(tracker.advance(to: at(99)) == false)
        #expect(tracker.advance(to: at(105)) == true)
        #expect(tracker.phase == .effort(since: at(100)))
        #expect(tracker.advance(to: at(106)) == false)
        #expect(tracker.restRemaining(at: at(106)) == nil)
    }

    @Test("Skipping the rest starts the next set at once")
    func skipRest() {
        var tracker = StrengthSetTracker(start: start)
        tracker.finishSet(at: at(40), rest: .standard)
        tracker.skipRest(at: at(55))
        #expect(tracker.phase == .effort(since: at(55)))
    }

    @Test("A new set carries the exercise, reps and load of the one before")
    func carriesDetails() throws {
        let bench = StrengthExerciseID(rawValue: "bench-press")
        var tracker = StrengthSetTracker(start: start)
        tracker.finishSet(at: at(40), rest: RestDuration(seconds: 60))
        tracker.updateLastSet(exercise: bench, reps: 10, loadKilograms: 40)
        tracker.advance(to: at(100))
        tracker.finishSet(at: at(140), rest: RestDuration(seconds: 60))

        let second = try #require(tracker.sets.last)
        #expect(tracker.sets.count == 2)
        #expect(second.exercise == bench)
        #expect(second.reps == 10)
        #expect(second.loadKilograms == 40)
        #expect(second.start == at(100))
    }

    @Test("Negative reps or load are never stored")
    func clampsDetails() throws {
        var tracker = StrengthSetTracker(start: start)
        tracker.updateLastSet(exercise: nil, reps: 5, loadKilograms: 5)
        #expect(tracker.sets.isEmpty)

        tracker.finishSet(at: at(30), rest: .standard)
        tracker.updateLastSet(exercise: nil, reps: -3, loadKilograms: -2)
        let set = try #require(tracker.sets.first)
        #expect(set.reps == 0)
        #expect(set.loadKilograms == 0)
    }

    @Test("An absurd rest is clamped and rounded to the step")
    func clampsRest() {
        #expect(RestDuration(seconds: 3).clamped.seconds == 15)
        #expect(RestDuration(seconds: 5_000).clamped.seconds == 600)
        #expect(RestDuration(seconds: 97).clamped.seconds == 90)
        #expect(RestDuration.presets.allSatisfy { $0.clamped == $0 })
        #expect(RestDuration.standard.clamped == .standard)
    }

    @Test("A session in progress survives a relaunch")
    func roundTrip() throws {
        var tracker = StrengthSetTracker(start: start)
        tracker.finishSet(at: at(40), rest: .standard)
        tracker.updateLastSet(exercise: StrengthExerciseID(rawValue: "squat"), reps: 8, loadKilograms: nil)

        let data = try JSONEncoder().encode(tracker)
        let decoded = try JSONDecoder().decode(StrengthSetTracker.self, from: data)
        #expect(decoded == tracker)
        #expect(decoded.session.version == StrengthSession.currentVersion)
    }
}
