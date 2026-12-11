import FouleeDomain
import Foundation
import Testing

/// The exercise catalogue and the person's own exercises (#878).
@Suite("Strength exercises")
struct StrengthExerciseTests {
    private final class Store: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values[key] = nil }
    }

    @Test("Every identifier is unique, and every group has exercises")
    func catalogue() {
        let ids = StrengthCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(StrengthCatalog.all.count >= 50)
        for group in StrengthMuscleGroup.allCases {
            #expect(!StrengthExerciseLibrary().exercises(working: group).isEmpty, "\(group)")
        }
    }

    /// Stored on the wrist and sent to the iPhone: renaming one loses the
    /// sets recorded under it.
    @Test("The identifiers people's sets are stored under never change")
    func stableIdentifiers() throws {
        let bench = try #require(StrengthCatalog.exercise(StrengthExerciseID(rawValue: "bench-press")))
        #expect(bench.muscles.first == .chest)
        #expect(bench.equipment == .barbell)
        #expect(!bench.name.isEmpty)
        for id in ["squat", "deadlift", "pull-up", "lat-pulldown", "shoulder-press", "plank", "leg-press",
                   "pec-deck", "smith-machine-squat", "hack-squat", "lying-leg-curl", "seated-leg-curl"] {
            #expect(StrengthCatalog.exercise(StrengthExerciseID(rawValue: id)) != nil, "\(id)")
        }
    }

    @Test("A custom exercise is named, trimmed and found again")
    func custom() throws {
        var library = StrengthExerciseLibrary()
        #expect(library.addCustom(named: "   ") == nil)
        let added = library.addCustom(named: "  Tirage poitrine prise serrée  ", muscles: [.back])
        let made = try #require(added)
        #expect(made.name == "Tirage poitrine prise serrée")
        #expect(made.isCustom)
        #expect(made.id.rawValue.hasPrefix("custom-"))
        #expect(library.exercise(made.id) == made)
        #expect(library.exercises(working: .back).first == made)

        let again = library.addCustom(named: "tirage poitrine prise serrée")
        #expect(again?.id == made.id)
        #expect(library.custom.count == 1)
    }

    @Test("A long custom name is cut to fit a wrist")
    func longName() throws {
        var library = StrengthExerciseLibrary()
        let added = library.addCustom(named: String(repeating: "a", count: 100))
        let made = try #require(added)
        #expect(made.name.count == StrengthExerciseLibrary.nameLimit)
    }

    @Test("Recent exercises come first, without duplicates, at most eight")
    func recent() {
        var library = StrengthExerciseLibrary()
        let ids = StrengthCatalog.all.prefix(10).map(\.id)
        for id in ids { library.use(id) }
        library.use(ids[3])
        #expect(library.recentIDs.first == ids[3])
        #expect(library.recentIDs.count == StrengthExerciseLibrary.recentLimit)
        #expect(Set(library.recentIDs).count == library.recentIDs.count)
        #expect(library.recent.map(\.id) == library.recentIDs)
    }

    @Test("The library survives a round trip through the store, and ignores junk")
    func persistence() throws {
        let store = Store()
        var library = StrengthExerciseLibrary()
        let added = library.addCustom(named: "Presse à mollets")
        let made = try #require(added)
        library.use(made.id)
        library.write(to: store)
        #expect(StrengthExerciseLibrary(from: store) == library)

        store.values[StrengthExerciseLibrary.customKey] = Data("nope".utf8)
        #expect(StrengthExerciseLibrary(from: store).custom.isEmpty)
    }
}
