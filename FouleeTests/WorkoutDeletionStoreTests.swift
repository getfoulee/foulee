import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The sets of a session deleted from Santé go with it (#890).
@Suite("Workout deletion store")
struct WorkoutDeletionStoreTests {
    private static let start = Date(timeIntervalSince1970: 1_760_961_600)

    private func detail(_ leg: OutingLeg) -> SessionDetail {
        let set = StrengthSet(reps: 10, start: Self.start, end: Self.start.addingTimeInterval(30))
        return SessionDetail(leg: leg, start: Self.start, strength: StrengthSession(sets: [set]))
    }

    @Test("A deleted workout's sets are forgotten, the others' kept, the anchor carried")
    func forgetsDeleted() async throws {
        let suiteName = "WorkoutDeletionStoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let gone = OutingLeg(outingID: UUID(), index: 0)
        let kept = OutingLeg(outingID: UUID(), index: 0)
        SessionDetailStore.add(detail(gone), to: defaults)
        SessionDetailStore.add(detail(kept), to: defaults)
        let goneWorkout = UUID()
        let firstAnchor = Data([1])

        try await WorkoutDeletionStore.forgetDeleted(reading: { anchor in
            #expect(anchor == nil)
            return WorkoutChanges(
                added: [WorkoutLegLink(workoutID: goneWorkout, leg: gone), WorkoutLegLink(workoutID: UUID(), leg: kept)],
                deleted: [],
                anchor: firstAnchor
            )
        }, in: defaults)
        #expect(SessionDetailStore.details(of: [gone, kept], in: defaults).count == 2)

        try await WorkoutDeletionStore.forgetDeleted(reading: { anchor in
            #expect(anchor == firstAnchor)
            return WorkoutChanges(added: [], deleted: [goneWorkout], anchor: Data([2]))
        }, in: defaults)
        #expect(SessionDetailStore.details(of: [gone, kept], in: defaults).map(\.leg) == [kept])
    }
}
