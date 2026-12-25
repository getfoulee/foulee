import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The sets and steps the watch sent, kept on the iPhone (#881).
@Suite("Session detail store")
struct SessionDetailStoreTests {
    private static let start = Date(timeIntervalSince1970: 1_760_961_600)

    private func detail(_ leg: OutingLeg, reps: Int) -> SessionDetail {
        let set = StrengthSet(reps: reps, start: Self.start, end: Self.start.addingTimeInterval(30))
        return SessionDetail(leg: leg, start: Self.start, strength: StrengthSession(sets: [set]))
    }

    @Test("A detail sent twice is kept once, the last one winning")
    func keepsOnce() async throws {
        try await withSessionData { storage, _ in
            let leg = OutingLeg(outingID: UUID(), index: 0)
            SessionDetailStore.add(detail(leg, reps: 8), to: storage)
            SessionDetailStore.add(detail(leg, reps: 10), to: storage)
            let kept = SessionDetailStore.details(of: [leg], in: storage)
            #expect(kept.count == 1)
            #expect(kept.first?.strength?.sets.first?.reps == 10)
        }
    }

    @Test("Santé's details already kept are not written again (#1041)")
    func addMissingWritesOnlyNews() async throws {
        try await withSessionData { storage, _ in
            let leg = OutingLeg(outingID: UUID(), index: 0)
            SessionDetailStore.addMissing([detail(leg, reps: 8)], to: storage)
            let file = storage.directory.appending(path: "session-details.json")
            let written = try #require(try file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
            SessionDetailStore.addMissing([detail(leg, reps: 8)], to: storage)
            SessionDetailStore.addMissing([detail(leg, reps: 9)], to: storage)
            #expect(try file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate == written)
        }
    }

    @Test("A list an older version writes under the old key is read anew, with the file's own details (#1041)")
    func keptListFollowsWrites() async throws {
        try await withSessionData { storage, defaults in
            let first = OutingLeg(outingID: UUID(), index: 0)
            let second = OutingLeg(outingID: UUID(), index: 0)
            SessionDetailStore.add(detail(first, reps: 8), to: storage)
            #expect(SessionDetailStore.all(in: storage).count == 1)
            defaults.set(try JSONEncoder().encode([detail(second, reps: 6)]), forKey: "watch.sessionDetails")
            #expect(SessionDetailStore.all(in: storage).count == 2)
            #expect(defaults.data(forKey: "watch.sessionDetails") == nil)
        }
    }

    @Test("The list of v1.74.1 leaves the defaults for the file at the first read, and is read from there")
    func movesOldList() async throws {
        try await withSessionData { storage, defaults in
            let leg = OutingLeg(outingID: UUID(), index: 0)
            defaults.set(try JSONEncoder().encode([detail(leg, reps: 8)]), forKey: "watch.sessionDetails")

            #expect(SessionDetailStore.details(of: [leg], in: storage) == [detail(leg, reps: 8)])
            #expect(defaults.data(forKey: "watch.sessionDetails") == nil)
            SessionDetailStore.add(detail(leg, reps: 10), to: storage)
            #expect(defaults.data(forKey: "watch.sessionDetails") == nil)
            #expect(SessionDetailStore.details(of: [leg], in: storage) == [detail(leg, reps: 10)])
        }
    }

    @Test("A deleted session's details are forgotten, the others kept (#1048)")
    func removes() async throws {
        try await withSessionData { storage, _ in
            let gone = OutingLeg(outingID: UUID(), index: 0)
            let kept = OutingLeg(outingID: UUID(), index: 0)
            SessionDetailStore.add(detail(gone, reps: 8), to: storage)
            SessionDetailStore.add(detail(kept, reps: 6), to: storage)
            SessionDetailStore.remove([gone], from: storage)
            #expect(SessionDetailStore.all(in: storage).map(\.leg) == [kept])
        }
    }

    @Test("A list that will not decode is never overwritten (#1011)")
    func unreadableStaysIntact() async throws {
        try await withSessionData { storage, defaults in
            let unreadable = Data(#"[{"from":"a later version"}]"#.utf8)
            defaults.set(unreadable, forKey: "watch.sessionDetails")
            let leg = OutingLeg(outingID: UUID(), index: 0)

            SessionDetailStore.add(detail(leg, reps: 8), to: storage)
            SessionDetailStore.addMissing([detail(leg, reps: 10)], to: storage)

            #expect(defaults.data(forKey: "watch.sessionDetails") == unreadable)
            #expect(defaults.data(forKey: SessionDetailStore.unreadableKey) == unreadable)
            #expect(SessionDetailStore.all(in: storage).isEmpty)
        }
    }

    @Test("A file that cannot be read is not an empty list: nothing is kept from it nor written over it (#1705)")
    func unreadableFileStaysIntact() async throws {
        try await withSessionData { storage, _ in
            let kept = OutingLeg(outingID: UUID(), index: 0)
            SessionDetailStore.add(detail(kept, reps: 8), to: storage)
            let file = storage.directory.appending(path: "session-details.json").path(percentEncoded: false)

            // There and unreadable, as before the first unlock.
            try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file)
            #expect(SessionDetailStore.all(in: storage).isEmpty)
            SessionDetailStore.add(detail(OutingLeg(outingID: UUID(), index: 0), reps: 10), to: storage)
            SessionDetailStore.remove([kept], from: storage)

            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file)
            #expect(SessionDetailStore.all(in: storage) == [detail(kept, reps: 8)])
        }
    }

    @Test("An outing finds the details of its legs only")
    func byLeg() async throws {
        try await withSessionData { storage, _ in
            let outing = UUID()
            let first = OutingLeg(outingID: outing, index: 0)
            let second = OutingLeg(outingID: outing, index: 1)
            SessionDetailStore.add(detail(second, reps: 5), to: storage)
            SessionDetailStore.add(detail(OutingLeg(outingID: UUID(), index: 0), reps: 3), to: storage)
            #expect(SessionDetailStore.details(of: [first, second], in: storage).map(\.leg) == [second])
        }
    }
}
