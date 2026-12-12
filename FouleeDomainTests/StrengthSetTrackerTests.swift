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

    @Test("Finishing a set records it and asks for a rest or another exercise")
    func finishSet() throws {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: RestDuration(seconds: 90))

        let set = try #require(tracker.sets.first)
        #expect(set.start == start)
        #expect(set.end == at(40))
        #expect(set.duration == 40)
        #expect(tracker.phase == .done(at: at(40)))

        tracker.rest(RestDuration(seconds: 90))
        #expect(tracker.phase == .rest(since: at(40), until: at(130)), "the rest counts from the end of the set")
        #expect(tracker.restRemaining(at: at(100)) == 30)
    }

    @Test("Closing the session records the set under way, with what it carries (#1004)")
    func closeRecordsTheSetUnderWay() throws {
        let chest = StrengthExerciseID(rawValue: "bench-press")
        var tracker = StrengthSetTracker(start: start)
        tracker.open(with: StrengthSetDetails(exercise: chest, reps: 10, loadKilograms: 40))
        tracker.startSet(at: at(10))

        let recorded = tracker.close(at: at(50))
        let closed = try #require(recorded)
        #expect(closed.start == at(10))
        #expect(closed.end == at(50))
        #expect(closed.exercise == chest)
        #expect(closed.reps == 10)
        #expect(tracker.sets == [closed])
        let again = tracker.close(at: at(60))
        #expect(again == nil, "a second close records nothing")
    }

    @Test("Closing the session outside a set records nothing (#1004)")
    func closeOutsideASet() {
        var tracker = StrengthSetTracker(start: start)
        let early = tracker.close(at: at(30))
        #expect(early == nil)
        tracker.startSet(at: at(30))
        tracker.finishSet(at: at(70), rest: .standard)
        tracker.rest(.standard)
        let resting = tracker.close(at: at(80))
        #expect(resting == nil)
        #expect(tracker.sets.count == 1)
    }

    @Test("« Autre exercice » waits for the next set without a rest, on that exercise")
    func switchExercise() throws {
        let chest = StrengthExerciseID(rawValue: "bench-press")
        let back = StrengthExerciseID(rawValue: "lat-pulldown")
        var tracker = StrengthSetTracker(start: start)
        tracker.open(with: StrengthSetDetails(exercise: chest, reps: 10, loadKilograms: 40))
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: .standard)

        tracker.switchExercise(to: back, earlier: StrengthSetDetails(exercise: back, reps: 12, loadKilograms: 35))
        #expect(tracker.phase == .ready(since: at(40)))
        #expect(tracker.restRemaining(at: at(41)) == nil)
        tracker.startSet(at: at(60))
        tracker.finishSet(at: at(100), rest: .standard)

        tracker.switchExercise(to: chest)
        tracker.startSet(at: at(110))
        tracker.finishSet(at: at(150), rest: .standard)

        let sets = tracker.sets.map { StrengthSetDetails($0) }
        #expect(sets == [
            StrengthSetDetails(exercise: chest, reps: 10, loadKilograms: 40),
            StrengthSetDetails(exercise: back, reps: 12, loadKilograms: 35),
            StrengthSetDetails(exercise: chest, reps: 10, loadKilograms: 40),
        ])
    }

    @Test("The exercise of the set waiting can change, and the wait goes on")
    func switchWhileWaiting() {
        let back = StrengthExerciseID(rawValue: "lat-pulldown")
        var tracker = StrengthSetTracker(start: start)
        tracker.switchExercise(to: back, earlier: StrengthSetDetails(exercise: back, reps: 12, loadKilograms: 35))
        #expect(tracker.phase == .ready(since: start))
        #expect(tracker.carried == StrengthSetDetails(exercise: back, reps: 12, loadKilograms: 35))

        tracker.startSet(at: at(10))
        tracker.switchExercise(to: nil)
        #expect(tracker.phase == .effort(since: at(10)), "never during a set")

        tracker.finishSet(at: at(40), rest: .standard)
        tracker.rest(RestDuration(seconds: 60))
        tracker.switchExercise(to: back)
        #expect(tracker.phase == .rest(since: at(40), until: at(100)), "the rest goes on")
        #expect(tracker.carried?.exercise == back)
    }

    @Test("The target set for the next set is what it records, then what is done carries on")
    func target() throws {
        let press = StrengthExerciseID(rawValue: "leg-press")
        var tracker = StrengthSetTracker(start: start)
        tracker.open(with: StrengthSetDetails(exercise: press, reps: 10, loadKilograms: 80))
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: .standard)
        tracker.updateLastSet(exercise: press, reps: 8, loadKilograms: 80)
        #expect(tracker.carried == StrengthSetDetails(exercise: press, reps: 8, loadKilograms: 80), "what was done, by default")

        tracker.rest(.standard)
        tracker.setTarget(reps: 10, loadKilograms: 90)
        #expect(tracker.sets.last?.reps == 8, "the set done stays as corrected")
        tracker.startSet(at: at(150))
        tracker.finishSet(at: at(190), rest: .standard)
        let second = try #require(tracker.sets.last)
        #expect(StrengthSetDetails(second) == StrengthSetDetails(exercise: press, reps: 10, loadKilograms: 90))
        #expect(tracker.next == nil)
    }

    @Test("A routine goes on to its rest, with no question")
    func routineRests() {
        var tracker = StrengthSetTracker(start: start)
        tracker.follow(RoutinePlan(routine: "Haut", exercises: [
            RoutineExercise(exercise: StrengthExerciseID(rawValue: "squat"), sets: 1, reps: 5, loadKilograms: 80, restSeconds: 120)
        ]))
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: .standard)
        #expect(tracker.phase == .rest(since: at(40), until: at(160)))
        tracker.switchExercise(to: nil)
        #expect(tracker.phase == .rest(since: at(40), until: at(160)))
    }

    @Test("A second tap during the rest records no empty set")
    func doubleTap() {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: .standard)
        tracker.finishSet(at: at(41), rest: .standard)
        #expect(tracker.sets.count == 1)
    }

    @Test("A session waits for its first set, and records nothing before it")
    func waitsForFirstSet() throws {
        var tracker = StrengthSetTracker(start: start)
        #expect(tracker.phase == .ready(since: start))
        tracker.finishSet(at: at(30), rest: .standard)
        #expect(tracker.sets.isEmpty)

        tracker.startSet(at: at(60))
        tracker.finishSet(at: at(100), rest: .standard)
        let first = try #require(tracker.sets.first)
        #expect(first.start == at(60))
        #expect(first.duration == 40)
    }

    @Test("A second « Commencer la série » leaves the set under way alone")
    func startTwice() {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: at(10))
        tracker.startSet(at: at(20))
        #expect(tracker.phase == .effort(since: at(10)))
    }

    @Test("A relaunch waits for the next set rather than assume one under way")
    func restoreWaits() {
        let tracker = StrengthSetTracker(start: start, restoring: [DateInterval(start: at(10), end: at(50))])
        #expect(tracker.phase == .ready(since: at(50)))
    }

    @Test("A rest that ends waits for the next set, from when it ended")
    func advance() {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: RestDuration(seconds: 60))
        tracker.rest(RestDuration(seconds: 60))

        #expect(tracker.advance(to: at(99)) == false)
        #expect(tracker.advance(to: at(105)) == true)
        #expect(tracker.phase == .ready(since: at(100)))
        #expect(tracker.advance(to: at(106)) == false)
        #expect(tracker.restRemaining(at: at(106)) == nil)
    }

    @Test("Starting a set during the rest ends the rest at once")
    func skipRest() {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: .standard)
        tracker.rest(.standard)
        tracker.startSet(at: at(55))
        #expect(tracker.phase == .effort(since: at(55)))
    }

    @Test("A new set carries the exercise, reps and load of the one before")
    func carriesDetails() throws {
        let bench = StrengthExerciseID(rawValue: "bench-press")
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: RestDuration(seconds: 60))
        tracker.updateLastSet(exercise: bench, reps: 10, loadKilograms: 40)
        tracker.advance(to: at(100))
        tracker.startSet(at: at(100))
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
        tracker.startSet(at: start)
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
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: .standard)
        tracker.updateLastSet(exercise: StrengthExerciseID(rawValue: "squat"), reps: 8, loadKilograms: nil)

        let data = try JSONEncoder().encode(tracker)
        let decoded = try JSONDecoder().decode(StrengthSetTracker.self, from: data)
        #expect(decoded == tracker)
        #expect(decoded.session.version == StrengthSession.currentVersion)
    }
}

/// Reps and load as the wrist enters and writes them (#877).
@Suite("Strength entry")
struct StrengthEntryTests {
    private let french = Locale(identifier: "fr_FR")

    @Test("Plates move by 2.5 kg, dumbbells by 0.5 kg")
    func steps() {
        #expect(StrengthEquipment.barbell.loadStep == 2.5)
        #expect(StrengthEquipment.dumbbell.loadStep == 0.5)
        #expect(StrengthEquipment.bodyweight.defaultLoad == nil)
        #expect(StrengthEntry.loadSteps.contains(StrengthEquipment.barbell.loadStep))
        #expect(StrengthEntry.repsRange.contains(StrengthEntry.defaultReps))
    }

    @Test("A set reads « 10 × 40 kg », its halves on their own")
    func text() {
        #expect(setText(reps: 10, loadKilograms: 40, locale: french) == "10\u{00A0}×\u{00A0}40\u{00A0}kg")
        #expect(setText(reps: 8, loadKilograms: 22.5, locale: french) == "8\u{00A0}×\u{00A0}22,5\u{00A0}kg")
        #expect(setText(reps: nil, loadKilograms: 40, locale: french) == "40\u{00A0}kg")
        #expect(setText(reps: 12, loadKilograms: nil, locale: french)?.hasPrefix("12") == true)
        #expect(setText(reps: nil, loadKilograms: nil) == nil)
        #expect(spokenLoadText(kilograms: 22.5, locale: french).contains("22,5"))
    }
}
