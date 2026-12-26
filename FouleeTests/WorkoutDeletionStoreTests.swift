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
        try await withSessionData { storage, defaults in
            let gone = OutingLeg(outingID: UUID(), index: 0)
            let kept = OutingLeg(outingID: UUID(), index: 0)
            SessionDetailStore.add(detail(gone), to: storage)
            SessionDetailStore.add(detail(kept), to: storage)
            let goneWorkout = UUID()
            let firstAnchor = Data([1])

            try await WorkoutDeletionStore.forgetDeleted(reading: { anchor in
                #expect(anchor == nil)
                return WorkoutChanges(
                    added: [WorkoutLegLink(workoutID: goneWorkout, leg: gone), WorkoutLegLink(workoutID: UUID(), leg: kept)],
                    deleted: [],
                    anchor: firstAnchor
                )
            }, in: storage)
            #expect(SessionDetailStore.details(of: [gone, kept], in: storage).count == 2)

            try await WorkoutDeletionStore.forgetDeleted(reading: { anchor in
                #expect(anchor == firstAnchor)
                return WorkoutChanges(added: [], deleted: [goneWorkout], anchor: Data([2]))
            }, in: storage)
            #expect(SessionDetailStore.details(of: [gone, kept], in: storage).map(\.leg) == [kept])
            #expect(defaults.object(forKey: "health.workoutLegLedger") == nil)
        }
    }

    @Test("A ledger that cannot be read is not started again from nothing: Santé is not asked (#1705)")
    func unreadableLedgerStaysIntact() async throws {
        try await withSessionData { storage, _ in
            let anchor = Data([1])
            try await WorkoutDeletionStore.forgetDeleted(reading: { _ in
                WorkoutChanges(added: [], deleted: [], anchor: anchor)
            }, in: storage)
            let file = storage.directory.appending(path: "workout-leg-ledger.json").path(percentEncoded: false)

            try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file)
            await #expect(throws: (any Error).self) {
                try await WorkoutDeletionStore.forgetDeleted(reading: { _ in
                    Issue.record("Santé was asked without the ledger's anchor")
                    return WorkoutChanges(added: [], deleted: [], anchor: nil)
                }, in: storage)
            }

            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file)
            try await WorkoutDeletionStore.forgetDeleted(reading: { kept in
                #expect(kept == anchor)
                return WorkoutChanges(added: [], deleted: [], anchor: anchor)
            }, in: storage)
        }
    }
}
