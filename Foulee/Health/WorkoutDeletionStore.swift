import FouleeDomain
import Foundation

/// Forgets the sets and interval steps of the workouts deleted from Santé
/// (#890), from Santé itself or any other app: a session gone from Santé
/// no longer counts in the progress nor in the Bilan's muscles. The rule is
/// `WorkoutLegLedger`; this keeps the ledger and its anchor.
///
/// **A file beside `SessionDetailStore`'s** (`SessionDataStorage`): no other
/// process reads it, nothing leaves the device. Up to v1.74.1 the ledger was
/// in `UserDefaults.standard` under `key`. A ledger an older version wrote
/// there after the file replaces it whole: that version rebuilt it from
/// Santé. A ledger that cannot be read throws before Santé is asked: it is
/// not started again from nothing.
nonisolated enum WorkoutDeletionStore {
    private static let key = "health.workoutLegLedger"

    /// Reads Santé's changes since the last call and forgets the details of
    /// the workouts deleted. The read of Santé leaves the caller's actor
    /// (`healthKitWorkoutChanges` is `@concurrent`); the ledger, a few
    /// hundred kilobytes at most, is decoded where it is called.
    static func forgetDeleted(
        reading changes: @Sendable (_ anchor: Data?) async throws -> WorkoutChanges,
        in storage: SessionDataStorage = .app
    ) async throws {
        let file: SessionDataFile<WorkoutLegLedger> = storage.file("workout-leg-ledger.json", legacyKey: key)
        var ledger = try file.value() ?? WorkoutLegLedger()
        let before = ledger
        let forgotten = ledger.apply(try await changes(ledger.anchor))
        if !forgotten.isEmpty {
            SessionDetailStore.remove(forgotten, from: storage)
        }
        if ledger != before {
            file.write(ledger)
        }
    }
}
