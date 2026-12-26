import FouleeDomain
import Foundation

/// How long the store waits on the system (issue #972), apart from
/// `WatchWorkoutStore.swift`, which had reached the 500 lines SwiftLint allows.
extension WatchWorkoutStore {
    /// `operation`, given up on after `limit` (issue #972): a HealthKit or
    /// mirror continuation that never resumes once held `stop()` — and the
    /// « Enregistrement… » screen over every control — for good.
    func bounded<T: Sendable>(
        _ limit: Duration,
        _ operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        let wait = deadline
        return try await Deadline.run(operation, expiringAfter: { await wait(limit) })
    }

    /// The wait the two steps of one change of sport share, from `began`:
    /// each call waits for what is left of `saveDeadline`, `sideDeadline` at
    /// least. « Arrêter » waits for the change, so a deadline for each step
    /// held it twice as long; a next leg that opens after its share is taken
    /// late (`takeLate`).
    func changeDeadline(from began: Date) -> @Sendable () async -> Void {
        let wait = deadline
        let clock = date
        return {
            let left = Self.saveDeadline - .seconds(clock.now.timeIntervalSince(began))
            await wait(max(left, Self.sideDeadline))
        }
    }

    /// Long enough for Santé to save an hour of route on a busy watch; short
    /// enough that the summary, with « Réessayer », comes in the end.
    nonisolated static let saveDeadline: Duration = .seconds(60)
    /// How long a start waits for the launch's recovery, as on the iPhone
    /// (`SessionOwner.recoveryDeadline`).
    nonisolated static let recoveryDeadline: Duration = .seconds(10)
    /// For what the outing can do without: the phone's last snapshot, the climb.
    nonisolated static let sideDeadline: Duration = .seconds(5)
}
