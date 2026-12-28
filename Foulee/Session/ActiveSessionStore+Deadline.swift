import FouleeDomain
import Foundation

/// How long the store waits on the system (ADR 0029, D3), as the watch does:
/// HealthKit, CoreMotion and ActivityKit answer through continuations that
/// may never resume, and one that does not must not hold « Arrêter ».
extension ActiveSessionStore {
    /// For the session's opening, its end and the save without it. Well
    /// above the 20 s a route may take once its workout is in Santé
    /// (`WorkoutEngine.saveRoute`): a save given up on there would be made
    /// a second time.
    nonisolated static let saveDeadline: Duration = .seconds(40)
    /// For what the outing can do without: the steps by activity, the end of
    /// the Live Activity, the outing's best.
    nonisolated static let sideDeadline: Duration = .seconds(5)

    /// `operation`, given up on after `limit` on the store's clock.
    func bounded<T: Sendable>(
        _ limit: Duration,
        _ operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        let clock = clock
        return try await Deadline.run(operation, expiringAfter: { try? await clock.sleep(for: limit) })
    }

    /// What `operation` returns within `limit`, or `nil` with a line in the
    /// log naming `step` when it failed or did not answer.
    func inTime<T: Sendable>(
        _ limit: Duration,
        _ step: String,
        _ operation: @escaping @Sendable () async throws -> T
    ) async -> T? {
        await FouleeLog.session.fallback(step) { try await self.bounded(limit, operation) }
    }

    /// Whether the session's builder saved the outing, once `opening` is over.
    ///
    /// A session that failed or did not answer in time is ended and dropped
    /// before the caller saves the outing itself: left open, it would be taken
    /// back at the next launch as an outing under way, and one that answered
    /// late would save the outing a second time.
    func savedBySession(_ recorded: SessionRecord, route: [LocationFix], after opening: Task<Void, Never>?) async -> Bool {
        let workoutSession = workoutSession
        let saved = await inTime(Self.saveDeadline, "session iPhone non terminée, enregistrement sans elle") {
            await opening?.value
            return try await workoutSession.finish(recorded, route)
        }
        if let saved { return saved }
        _ = await inTime(Self.sideDeadline, "abandon de la session iPhone") { await workoutSession.discard() }
        return false
    }
}
