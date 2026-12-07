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
        #expect(RoutineBook.isTransfer(book.transferUserInfo))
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
