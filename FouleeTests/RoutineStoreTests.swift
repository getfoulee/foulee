import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The routines kept on the iPhone and sent to the wrist (#883).
@MainActor
@Suite("Routine store")
struct RoutineStoreTests {
    private static let now = Date(timeIntervalSince1970: 1_760_961_600)

    private final class Published {
        var books: [RoutineBook] = []
    }

    private func withStore(_ body: (RoutineStore, UserDefaults, Published) throws -> Void) throws {
        let suiteName = "RoutineStoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let published = Published()
        let store = withDependencies {
            $0.date = .constant(Self.now)
        } operation: {
            RoutineStore(defaults: defaults) { published.books.append($0) }
        }
        try body(store, defaults, published)
    }

    @Test("The examples come first, and nothing is sent before a change")
    func examples() throws {
        try withStore { store, _, published in
            #expect(store.routines.count == 3)
            #expect(published.books.isEmpty)
        }
    }

    @Test("A routine saved, moved or deleted is kept and sent, dated now")
    func changes() throws {
        try withStore { store, defaults, published in
            let routine = Routine(name: "Dos", content: .strength([]))
            store.save(routine)
            #expect(store.routines.last == routine)
            store.move(from: IndexSet(integer: 3), to: 0)
            #expect(store.routines.first == routine)
            store.delete(at: IndexSet(integer: 0))
            #expect(!store.routines.contains(routine))
            #expect(published.books.count == 3)
            #expect(published.books.last?.updatedAt == Self.now)
            #expect(RoutineStore.stored(in: defaults).routines == store.routines)
        }
    }

    @Test("Saving a routine again replaces it")
    func replaces() throws {
        try withStore { store, _, _ in
            var routine = try #require(store.routines.first)
            routine.name = "Pecs"
            store.save(routine)
            #expect(store.routines.first?.name == "Pecs")
            #expect(store.routines.count == 3)
        }
    }
}
