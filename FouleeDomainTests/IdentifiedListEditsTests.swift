import FouleeDomain
import Foundation
import Testing

/// The edits the strength editors make to their lists (#1564).
@Suite("Identified list edits")
struct IdentifiedListEditsTests {
    private struct Item: Identifiable, Equatable {
        let id: Int
        var name = ""
    }

    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("An update lands on the element of the same identity")
    func update() {
        var items = [Item(id: 1), Item(id: 2), Item(id: 3)]
        items.update(Item(id: 2, name: "squat"))
        #expect(items == [Item(id: 1), Item(id: 2, name: "squat"), Item(id: 3)])
    }

    @Test("An update for an element that left the list changes nothing")
    func updateAfterRemoval() {
        var items = [Item(id: 1), Item(id: 2)]
        items.remove(id: 2)
        items.update(Item(id: 2, name: "squat"))
        #expect(items == [Item(id: 1)])
    }

    @Test("Removing the last element, or one that is not there, stays in bounds")
    func remove() {
        var items = [Item(id: 1), Item(id: 2)]
        items.remove(id: 2)
        items.remove(id: 2)
        items.remove(id: 1)
        #expect(items.isEmpty)
        items.remove(id: 1)
        #expect(items.isEmpty)
    }

    @Test("An element moves one place up or down")
    func move() {
        var items = [Item(id: 1), Item(id: 2), Item(id: 3)]
        items.move(id: 3, by: -1)
        #expect(items.map(\.id) == [1, 3, 2])
        items.move(id: 1, by: 1)
        #expect(items.map(\.id) == [3, 1, 2])
    }

    @Test("The first cannot go up, the last cannot go down, a stranger cannot move")
    func moveAtTheEnds() {
        var items = [Item(id: 1), Item(id: 2)]
        #expect(!items.canMove(id: 1, by: -1))
        #expect(items.canMove(id: 1, by: 1))
        #expect(!items.canMove(id: 2, by: 1))
        #expect(items.canMove(id: 2, by: -1))
        #expect(!items.canMove(id: 9, by: 1))
        #expect(!items.canMove(id: 1, by: 0))
        items.move(id: 1, by: -1)
        items.move(id: 2, by: 1)
        items.move(id: 9, by: 1)
        #expect(items.map(\.id) == [1, 2])
    }

    @Test("A set added to an empty session starts with it")
    func firstSet() {
        let added = StrengthSet.added(after: [], sessionStart: start)
        #expect(added == StrengthSet(start: start, end: start))
    }

    @Test("A set added after others copies the last one and starts where it ended")
    func nextSet() {
        let squat = StrengthExerciseID(rawValue: "squat")
        let last = StrengthSet(exercise: squat, reps: 8, loadKilograms: 60, start: start, end: start.addingTimeInterval(40))
        let added = StrengthSet.added(after: [StrengthSet(start: start, end: start), last], sessionStart: start)
        #expect(added.exercise == squat)
        #expect(added.reps == 8)
        #expect(added.loadKilograms == 60)
        #expect(added.start == last.end)
        #expect(added.end == last.end)
    }

    @Test("An exercise added to an empty routine is three sets of the catalogue's first")
    func firstExercise() {
        let added = RoutineExercise.added(after: [])
        #expect(added.exercise == StrengthCatalog.all[0].id)
        #expect(added.sets == 3)
        #expect(added.reps == StrengthEntry.defaultReps)
        #expect(added.loadKilograms == nil)
        #expect(added.restSeconds == RestDuration.standard.seconds)
    }

    @Test("An exercise added after others takes the last one's targets under its own identity")
    func nextExercise() {
        let last = RoutineExercise(exercise: StrengthExerciseID(rawValue: "squat"), sets: 5, reps: 5, loadKilograms: 80, restSeconds: 180)
        let added = RoutineExercise.added(after: [last])
        #expect(added.id != last.id)
        #expect(added.exercise == last.exercise)
        #expect(added.sets == 5)
        #expect(added.reps == 5)
        #expect(added.loadKilograms == 80)
        #expect(added.restSeconds == 180)
    }
}
