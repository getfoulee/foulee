import FouleeDomain
import Foundation

/// Forgets the sets and interval steps of the workouts deleted from Santé
/// (#890), from Santé itself or any other app: a session gone from Santé
/// no longer counts in the progress nor in the Bilan's muscles. The rule is
/// `WorkoutLegLedger`; this keeps the ledger and its anchor.
///
/// **In `UserDefaults.standard`**, beside `SessionDetailStore`: no other
/// process reads it, nothing leaves the device.
nonisolated enum WorkoutDeletionStore {
    private static let key = "health.workoutLegLedger"

    /// Reads Santé's changes since the last call and forgets the details of
    /// the workouts deleted. The read of Santé leaves the caller's actor
    /// (`healthKitWorkoutChanges` is `@concurrent`); the ledger, a few
    /// hundred kilobytes at most, is decoded where it is called.
    static func forgetDeleted(
        reading changes: @Sendable (_ anchor: Data?) async throws -> WorkoutChanges,
        in defaults: UserDefaults = .standard
    ) async throws {
        var ledger = defaults.decoded(WorkoutLegLedger.self, forKey: key) ?? WorkoutLegLedger()
        let before = ledger
        let forgotten = ledger.apply(try await changes(ledger.anchor))
        if !forgotten.isEmpty {
            SessionDetailStore.remove(forgotten, from: defaults)
        }
        if ledger != before {
            defaults.setEncoded(ledger, forKey: key)
        }
    }
}
