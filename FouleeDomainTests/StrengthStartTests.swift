import FouleeDomain
import Foundation
import Testing

/// The first set of a free strength session, chosen on the wrist before it
/// starts (#949).
@Suite("Strength start")
struct StrengthStartTests {
    private final class Store: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values[key] = nil }
    }

    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let squat = StrengthExerciseID(rawValue: "squat")
    private let bench = StrengthExerciseID(rawValue: "bench-press")

    private func at(_ seconds: TimeInterval) -> Date {
        start.addingTimeInterval(seconds)
    }

    private func set(_ exercise: StrengthExerciseID?, reps: Int?, load: Double?, at seconds: TimeInterval) -> StrengthSet {
        StrengthSet(exercise: exercise, reps: reps, loadKilograms: load, start: at(seconds), end: at(seconds + 30))
    }

    @Test("The first set carries the exercise, reps and load chosen at the start")
    func firstSetCarriesTheChoice() throws {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.open(with: StrengthSetDetails(exercise: squat, reps: 8, loadKilograms: 60))
        #expect(tracker.carried == StrengthSetDetails(exercise: squat, reps: 8, loadKilograms: 60))

        tracker.finishSet(at: at(40), rest: .standard)
        let first = try #require(tracker.sets.first)
        #expect(first.exercise == squat)
        #expect(first.reps == 8)
        #expect(first.loadKilograms == 60)
    }

    @Test("The sets after the first carry the last one, as before")
    func nextSetsCarryTheLast() throws {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.open(with: StrengthSetDetails(exercise: squat, reps: 8, loadKilograms: 60))
        tracker.finishSet(at: at(40), rest: .standard)
        tracker.updateLastSet(exercise: bench, reps: 10, loadKilograms: 40)
        tracker.startSet(at: at(60))
        tracker.finishSet(at: at(100), rest: .standard)

        let second = try #require(tracker.sets.last)
        #expect(second.exercise == bench)
        #expect(second.reps == 10)
        #expect(second.loadKilograms == 40)
    }

    @Test("A free start names the exercise alone, and none changes nothing")
    func freeStart() throws {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        #expect(tracker.carried == nil)
        tracker.open(with: StrengthSetDetails(exercise: squat))
        tracker.finishSet(at: at(40), rest: .standard)

        let first = try #require(tracker.sets.first)
        #expect(first.exercise == squat)
        #expect(first.reps == nil)
        #expect(first.loadKilograms == nil)
    }

    @Test("The start's choice is ignored once a set is recorded")
    func openAfterASet() {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.finishSet(at: at(40), rest: .standard)
        tracker.open(with: StrengthSetDetails(exercise: squat, reps: 8))
        #expect(tracker.opening == nil)
        #expect(tracker.carried == StrengthSetDetails())
    }

    @Test("Negative reps or load from the start are clamped to zero")
    func clamped() {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.open(with: StrengthSetDetails(exercise: squat, reps: -3, loadKilograms: -5))
        #expect(tracker.carried == StrengthSetDetails(exercise: squat, reps: 0, loadKilograms: 0))
    }

    @Test("« Planifier » offers the reps and load of the exercise's last set")
    func prefilledFromTheLastSet() {
        var last = StrengthLastSets()
        last.record([
            set(squat, reps: 10, load: 50, at: 0),
            set(bench, reps: 12, load: 30, at: 60),
            set(squat, reps: 8, load: 60, at: 120),
        ])
        #expect(last.firstSet(of: squat) == StrengthSetDetails(exercise: squat, reps: 8, loadKilograms: 60))
        #expect(last.lastTimeText(of: squat, locale: Locale(identifier: "fr_FR")) == "8\u{00A0}×\u{00A0}60\u{00A0}kg")
        #expect(last.lastTimeText(of: StrengthExerciseID(rawValue: "plank")) == nil)
        #expect(last.firstSet(of: bench) == StrengthSetDetails(exercise: bench, reps: 12, loadKilograms: 30))
    }

    @Test("An exercise never done offers nothing, so the entry's defaults apply")
    func neverDone() {
        let deadlift = StrengthExerciseID(rawValue: "deadlift")
        #expect(StrengthLastSets().firstSet(of: deadlift) == StrengthSetDetails(exercise: deadlift))
    }

    @Test("A set with no exercise, or nothing entered, is not kept")
    func ignoresEmptySets() {
        var last = StrengthLastSets()
        last.record([set(squat, reps: 8, load: 60, at: 0)])
        last.record([set(nil, reps: 5, load: 100, at: 60), set(squat, reps: nil, load: nil, at: 120)])
        #expect(last.firstSet(of: squat) == StrengthSetDetails(exercise: squat, reps: 8, loadKilograms: 60))
    }

    @Test("A set at body weight is offered at body weight")
    func bodyWeight() {
        let pullUp = StrengthExerciseID(rawValue: "pull-up")
        var last = StrengthLastSets()
        last.record([set(pullUp, reps: 12, load: nil, at: 0)])
        #expect(last.firstSet(of: pullUp) == StrengthSetDetails(exercise: pullUp, reps: 12))
    }

    @Test("The last sets are kept and read back")
    func persisted() {
        let store = Store()
        var last = StrengthLastSets()
        last.record([set(squat, reps: 8, load: 60, at: 0)])
        last.write(to: store)

        #expect(StrengthLastSets(from: store) == last)
        store.set(Data("garbage".utf8), forKey: StrengthLastSets.key)
        #expect(StrengthLastSets(from: store) == StrengthLastSets())
    }
}
