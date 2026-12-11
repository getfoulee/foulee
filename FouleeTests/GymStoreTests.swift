import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The gyms kept on the iPhone and sent to the wrist (#983).
@MainActor
@Suite("Gym store")
struct GymStoreTests {
    private static let now = Date(timeIntervalSince1970: 1_760_961_600)

    private final class Published {
        var books: [GymBook] = []
    }

    @Test("No gym at first; a gym saved is kept, dated and sent")
    func saves() throws {
        let suiteName = "GymStoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let published = Published()
        let store = withDependencies {
            $0.date = .constant(Self.now)
        } operation: {
            GymStore(defaults: defaults) { published.books.append($0) }
        }
        #expect(store.items.isEmpty)

        var gym = Gym(name: "Salle du centre", emptyWeights: [StrengthExerciseID(rawValue: "leg-press"): 50])
        store.save(gym)
        gym.name = "Centre"
        store.save(gym)

        #expect(store.items == [gym])
        let sent = try #require(published.books.last)
        #expect(sent.updatedAt == Self.now)
        #expect(sent.gyms == [gym])
        #expect(GymBookPreference.read(from: defaults) == sent)

        store.delete(at: [0])
        #expect(published.books.last?.gyms.isEmpty == true)
    }
}
