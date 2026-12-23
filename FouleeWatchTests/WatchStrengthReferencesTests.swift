import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// A strength session reads its exercises, last sets and gyms once, not on
/// every HealthKit batch (#1036).
@Suite("Watch strength references")
struct WatchStrengthReferencesTests {
    final class CountingPreferences: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        var reads = 0
        func object(forKey key: String) -> Any? {
            reads += 1
            return values[key]
        }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values[key] = nil }
    }

    private func session(
        _ preferences: CountingPreferences = CountingPreferences()
    ) async -> (WorkoutHealthKitStub, WatchWorkoutStore) {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.strength.preferences = preferences
        await store.start(activity: .strength)
        store.startSet()
        return (stub, store)
    }

    @Test("A HealthKit batch during a strength session reads nothing kept")
    func batchesReadNothing() async {
        let preferences = CountingPreferences()
        let (stub, store) = await session(preferences)
        store.refreshActivityTotals(at: stub.clock.now)
        let before = preferences.reads
        for _ in 0..<5 {
            stub.clock.advance(by: 10)
            store.refreshActivityTotals(at: stub.clock.now)
        }
        #expect(preferences.reads == before)
    }

    @Test("An exercise created mid-session is in the library at once")
    func writesRefresh() async throws {
        let (_, store) = await session()
        _ = store.strength.exerciseLibrary
        let id = try #require(store.strength.addExercise(named: "Tirage poitrine"))
        #expect(store.strength.exerciseLibrary.exercise(id)?.name == "Tirage poitrine")
    }

    @Test("What the iPhone sends mid-session is read again")
    func syncRefreshes() async {
        let preferences = CountingPreferences()
        let (_, store) = await session(preferences)
        _ = store.strength.exerciseLibrary
        let before = preferences.reads
        store.strength.forgetReferences()
        _ = store.strength.exerciseLibrary
        #expect(preferences.reads > before)
    }
}
