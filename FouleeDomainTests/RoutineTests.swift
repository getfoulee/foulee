import FouleeDomain
import Foundation
import Testing

/// Routines prepared on the iPhone for the wrist (#883).
@Suite("Routines")
struct RoutineTests {
    private final class Store: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values[key] = nil }
    }

    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("The examples name exercises of the catalogue and plans their sport can run")
    func examples() {
        let book = RoutineBook.examples(at: now)
        #expect(book.routines.count == 3)
        for routine in book.routines {
            switch routine.content {
            case .strength(let exercises):
                #expect(!exercises.isEmpty)
                for item in exercises { #expect(StrengthCatalog.exercise(item.exercise) != nil, "\(item.exercise)") }
                #expect(routine.activity == .strength)
            case .intervals(let sport, let plan):
                #expect(plan.isAllowed(for: sport.descriptor))
                #expect(IntervalPlan.isOffered(to: sport.descriptor))
            }
        }
    }

    @Test("A book crosses WatchConnectivity and back")
    func transfer() throws {
        let book = RoutineBook.examples(at: now)
        #expect(try #require(RoutineBook(transferUserInfo: book.transferUserInfo)) == book)
        #expect(RoutineBook(transferUserInfo: ["lastSport": Data()]) == nil)

        var newer = book
        newer.version = RoutineBook.currentVersion + 1
        #expect(RoutineBook(transferUserInfo: newer.transferUserInfo) == nil)
    }

    @Test("A device keeps the newest book, whatever the order of delivery")
    func keepsNewest() {
        let store = Store()
        let newer = RoutineBook(updatedAt: now, routines: [])
        let older = RoutineBook.examples(at: now.addingTimeInterval(-60))
        #expect(RoutineBookPreference.keep(newer, in: store))
        #expect(!RoutineBookPreference.keep(older, in: store))
        #expect(RoutineBookPreference.read(from: store) == newer)
    }

    @Test("Targets read « 4 × 10 · 40 kg », sets stay within 1 and 20")
    func targets() {
        let french = Locale(identifier: "fr_FR")
        let bench = RoutineExercise(exercise: StrengthExerciseID(rawValue: "bench-press"), sets: 4, reps: 10, loadKilograms: 40)
        #expect(bench.targetText(locale: french) == "4\u{00A0}×\u{00A0}10 · 40\u{00A0}kg")
        #expect(RoutineExercise(exercise: bench.exercise, sets: 50, reps: 10, loadKilograms: nil).sets == 20)
        #expect(Routine(name: String(repeating: "a", count: 99), content: .strength([])).name.count == Routine.nameLimit)
    }
}

/// A routine guiding the sets on the wrist (#884).
@Suite("Routine plan")
struct RoutinePlanTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let bench = StrengthExerciseID(rawValue: "bench-press")
    private let squat = StrengthExerciseID(rawValue: "squat")

    private var plan: RoutinePlan {
        RoutinePlan(routine: "Haut", exercises: [
            RoutineExercise(exercise: bench, sets: 2, reps: 10, loadKilograms: 40, restSeconds: 60),
            RoutineExercise(exercise: squat, sets: 2, reps: 8, loadKilograms: 60, restSeconds: 120)
        ])
    }

    @Test("A routine plans its sets in order, numbered within each exercise")
    func planned() {
        #expect(plan.planned.map(\.exercise) == [bench, bench, squat, squat])
        #expect(plan.planned.map(\.number) == [1, 2, 1, 2])
        #expect(plan.initialCount == 4)
        #expect(plan.current?.targetText(locale: Locale(identifier: "fr_FR")) == "10\u{00A0}×\u{00A0}40\u{00A0}kg")
    }

    @Test("Each set done takes its target and its rest, then the next comes")
    func guides() throws {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.follow(plan)
        tracker.finishSet(at: start.addingTimeInterval(30), rest: .standard)
        let first = try #require(tracker.sets.first)
        #expect(first.exercise == bench)
        #expect(first.reps == 10)
        #expect(first.loadKilograms == 40)
        #expect(tracker.phase == .rest(since: start.addingTimeInterval(30), until: start.addingTimeInterval(90)))
        #expect(tracker.plan?.current?.number == 2)
    }

    @Test("Skipping an exercise goes to the next one's first set")
    func skip() {
        var plan = plan
        plan.skipExercise()
        #expect(plan.current?.exercise == squat)
        #expect(plan.current?.number == 1)
        plan.skipExercise()
        #expect(plan.current == nil)
    }

    @Test("Adding a set extends the exercise under way")
    func add() {
        var plan = plan
        plan.advance()
        plan.addSet()
        #expect(plan.planned.map(\.exercise) == [bench, bench, bench, squat, squat])
        #expect(plan.planned.prefix(3).map(\.ofSets) == [3, 3, 3])
        #expect(plan.planned[2].number == 3)
        #expect(plan.current?.number == 2)
    }

    @Test("Once done, sets go back to carrying the last one's details")
    func done() throws {
        var tracker = StrengthSetTracker(start: start)
        tracker.startSet(at: start)
        tracker.follow(RoutinePlan(routine: "Court", exercises: [RoutineExercise(exercise: bench, sets: 1, reps: 5, loadKilograms: 50)]))
        tracker.finishSet(at: start.addingTimeInterval(30), rest: .standard)
        tracker.startSet(at: start.addingTimeInterval(40))
        tracker.finishSet(at: start.addingTimeInterval(70), rest: .standard)
        #expect(tracker.plan != nil)
        #expect(tracker.plan?.current == nil)
        #expect(tracker.sets.last?.reps == 5)
    }
}
