import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import Foulee

/// The iPhone holds one session at a time, and what is still running about
/// an outing that is over never reaches the session of the next one (#1704).
@Suite("PhoneWorkoutSessionHolder")
struct PhoneWorkoutSessionHolderTests {
    private let frozen = Date(timeIntervalSince1970: 1_700_000_000)

    /// The sessions a stub engine opened, in order, and what became of them.
    private final class Sessions {
        /// Kept alive: each one's identity names a session.
        var tokens: [NSObject] = []
        /// The sessions whose workout was saved, by the order they opened in.
        var saved: [Int] = []
        /// Holds the end of the first session's collection until released.
        let (released, release) = AsyncStream<Void>.makeStream()
        /// Tells the first session's collection is ending.
        let (ending, end) = AsyncStream<Void>.makeStream()

        var engine: WorkoutEngine {
            WorkoutEngine(
                isAvailable: { true },
                requestAuthorization: { _, _ in },
                startSession: { _, _, _, _ in
                    let token = NSObject()
                    self.tokens.append(token)
                    let index = self.tokens.count
                    return WorkoutSessionHandle(
                        sessionID: ObjectIdentifier(token),
                        builderID: ObjectIdentifier(token),
                        end: {},
                        endCollection: { _ in
                            guard index == 1 else { return }
                            self.end.yield()
                            for await _ in self.released { break }
                        },
                        finishWorkout: { _ in self.saved.append(index) },
                        collectionEndDate: { nil }
                    )
                }
            )
        }
    }

    private func outing(from start: TimeInterval, to end: TimeInterval) -> SessionRecord {
        var outing = SessionRecord(startedAt: frozen.addingTimeInterval(start), activity: .walking)
        outing.endedAt = frozen.addingTimeInterval(end)
        return outing
    }

    @Test("A finish given up on that ends later leaves the next outing its session")
    func lateFinishLeavesTheNextSession() async throws {
        let sessions = Sessions()
        let holder = PhoneWorkoutSessionHolder()
        holder.engine = sessions.engine
        let first = outing(from: 0, to: 600)
        let second = outing(from: 700, to: 1_300)

        try await holder.start(.walking, at: first.startedAt)
        let late = Task { try await holder.finish(first) }
        for await _ in sessions.ending { break }
        // The store gave up on that finish and dropped the session; the next
        // outing opens its own.
        holder.discard()
        try await holder.start(.walking, at: second.startedAt)
        try #require(sessions.tokens.count == 2)

        sessions.release.yield()
        _ = try await late.value

        // The second outing still has its session, and is saved by it.
        #expect(try await holder.finish(second))
        #expect(sessions.saved.last == 2)
    }

    @Test("A finish given up on, its session dropped, saves no workout when it ends later (#1703)")
    func droppedFinishSavesNothing() async throws {
        let sessions = Sessions()
        let holder = PhoneWorkoutSessionHolder()
        holder.engine = sessions.engine
        let first = outing(from: 0, to: 600)

        try await holder.start(.walking, at: first.startedAt)
        let late = Task { try await holder.finish(first) }
        for await _ in sessions.ending { break }
        // The store gave up on that finish, dropped the session and saved
        // the outing itself.
        holder.discard()
        sessions.release.yield()

        #expect(try await !late.value)
        #expect(sessions.saved.isEmpty)
    }
}
