import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The sets and steps the watch sent, kept on the iPhone (#881).
@Suite("Session detail store")
struct SessionDetailStoreTests {
    private static let start = Date(timeIntervalSince1970: 1_760_961_600)

    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let suiteName = "SessionDetailStoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try body(defaults)
    }

    private func detail(_ leg: OutingLeg, reps: Int) -> SessionDetail {
        let set = StrengthSet(reps: reps, start: Self.start, end: Self.start.addingTimeInterval(30))
        return SessionDetail(leg: leg, start: Self.start, strength: StrengthSession(sets: [set]))
    }

    @Test("A detail sent twice is kept once, the last one winning")
    func keepsOnce() throws {
        try withDefaults { defaults in
            let leg = OutingLeg(outingID: UUID(), index: 0)
            SessionDetailStore.add(detail(leg, reps: 8), to: defaults)
            SessionDetailStore.add(detail(leg, reps: 10), to: defaults)
            let kept = SessionDetailStore.details(of: [leg], in: defaults)
            #expect(kept.count == 1)
            #expect(kept.first?.strength?.sets.first?.reps == 10)
        }
    }

    /// Counts what is written under the details' key.
    nonisolated final class CountingDefaults: UserDefaults, @unchecked Sendable {
        var writes = 0
        override func set(_ value: Any?, forKey defaultName: String) {
            if defaultName == "watch.sessionDetails" { writes += 1 }
            super.set(value, forKey: defaultName)
        }
    }

    @Test("Santé's details already kept are not written again (#1041)")
    func addMissingWritesOnlyNews() throws {
        let suiteName = "SessionDetailStoreTests-\(UUID().uuidString)"
        let defaults = try #require(CountingDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let leg = OutingLeg(outingID: UUID(), index: 0)
        SessionDetailStore.addMissing([detail(leg, reps: 8)], to: defaults)
        SessionDetailStore.addMissing([detail(leg, reps: 8)], to: defaults)
        SessionDetailStore.addMissing([detail(leg, reps: 9)], to: defaults)
        #expect(defaults.writes == 1)
    }

    @Test("A list written since the last read is read anew (#1041)")
    func keptListFollowsWrites() throws {
        try withDefaults { defaults in
            let first = OutingLeg(outingID: UUID(), index: 0)
            let second = OutingLeg(outingID: UUID(), index: 0)
            SessionDetailStore.add(detail(first, reps: 8), to: defaults)
            #expect(SessionDetailStore.all(in: defaults).count == 1)
            let written = try JSONEncoder().encode([detail(first, reps: 8), detail(second, reps: 6)])
            defaults.set(written, forKey: "watch.sessionDetails")
            #expect(SessionDetailStore.all(in: defaults).count == 2)
        }
    }

    @Test("A deleted session's details are forgotten, the others kept (#1048)")
    func removes() throws {
        try withDefaults { defaults in
            let gone = OutingLeg(outingID: UUID(), index: 0)
            let kept = OutingLeg(outingID: UUID(), index: 0)
            SessionDetailStore.add(detail(gone, reps: 8), to: defaults)
            SessionDetailStore.add(detail(kept, reps: 6), to: defaults)
            SessionDetailStore.remove([gone], from: defaults)
            #expect(SessionDetailStore.all(in: defaults).map(\.leg) == [kept])
        }
    }

    @Test("A list that will not decode is never overwritten (#1011)")
    func unreadableStaysIntact() throws {
        try withDefaults { defaults in
            let unreadable = Data(#"[{"from":"a later version"}]"#.utf8)
            defaults.set(unreadable, forKey: "watch.sessionDetails")
            let leg = OutingLeg(outingID: UUID(), index: 0)

            SessionDetailStore.add(detail(leg, reps: 8), to: defaults)
            SessionDetailStore.addMissing([detail(leg, reps: 10)], to: defaults)

            #expect(defaults.data(forKey: "watch.sessionDetails") == unreadable)
            #expect(defaults.data(forKey: SessionDetailStore.unreadableKey) == unreadable)
            #expect(SessionDetailStore.all(in: defaults).isEmpty)
        }
    }

    @Test("An outing finds the details of its legs only")
    func byLeg() throws {
        try withDefaults { defaults in
            let outing = UUID()
            let first = OutingLeg(outingID: outing, index: 0)
            let second = OutingLeg(outingID: outing, index: 1)
            SessionDetailStore.add(detail(second, reps: 5), to: defaults)
            SessionDetailStore.add(detail(OutingLeg(outingID: UUID(), index: 0), reps: 3), to: defaults)
            #expect(SessionDetailStore.details(of: [first, second], in: defaults).map(\.leg) == [second])
        }
    }
}
