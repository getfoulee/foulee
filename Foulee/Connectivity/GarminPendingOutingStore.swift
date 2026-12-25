import FouleeDomain
import Foundation
import os

/// The outings saved on the Garmin watch that Santé doesn't have yet (ADR 0009,
/// D2), between the BLE delivery of their summary and the day Garmin Connect
/// writes them to Santé. The rules are `GarminPendingOutings`; this only keeps
/// the list.
///
/// **Persisted, in a file of the app's own container** (`SessionDataStorage`),
/// written with `FileProtection`: iOS wakes the app on BLE activity, screen
/// locked or not, and kills it again, and no other process reads the list.
/// The widgets see the outings through the minutes the app publishes, never
/// through this list. Up to v1.74.1 it was in `UserDefaults.standard` under
/// `key`, and `SessionDataFile` brings it over.
///
/// Behind a lock, like `GarminWaterStore` (#779): the SDK's queue adds while a
/// HealthKit read prunes, and a prune written over an add would lose an outing
/// the watch already let go.
///
/// A file that is there and cannot be read is not an empty list (#1705):
/// nothing is written after such a read, so the outings it holds stay.
nonisolated enum GarminPendingOutingStore {
    private static let key = "garmin.connectiq.pendingOutings"
    private static let lock = OSAllocatedUnfairLock<Void>()

    /// Keeps `summary` once, however many times the watch delivers it.
    static func add(_ summary: GarminSessionSummary, to storage: SessionDataStorage = .app) {
        lock.withLockUnchecked {
            guard let stored = try? stored(in: storage) else {
                return FouleeLog.session.error("sorties Garmin en attente illisibles, rien n'est réécrit")
            }
            write(GarminPendingOutings.adding(summary, to: stored), to: storage)
        }
    }

    /// The outings Santé doesn't cover yet. Those it now covers, or that the
    /// streak can no longer reach, are dropped from the store on the way.
    static func remaining(
        healthKitWorkouts: [ActiveMinutes.WorkoutInterval],
        now: Date = .now,
        storage: SessionDataStorage = .app
    ) -> [GarminSessionSummary] {
        lock.withLockUnchecked {
            guard let stored = try? stored(in: storage) else { return [] }
            let kept = GarminPendingOutings.remaining(stored, healthKitWorkouts: healthKitWorkouts, now: now)
            if kept != stored {
                write(kept, to: storage)
            }
            return kept
        }
    }

    static func read(from storage: SessionDataStorage = .app) -> [GarminSessionSummary] {
        lock.withLockUnchecked { (try? stored(in: storage)) ?? [] }
    }

    /// The list's file. An outing an older version wrote under the key after
    /// the file wins over the file's of the same start, and the file's other
    /// outings stay.
    private static func file(in storage: SessionDataStorage) -> SessionDataFile<[GarminSessionSummary]> {
        storage.file("garmin-pending-outings.json", legacyKey: key) { newer, file in
            newer.reduce(file) { GarminPendingOutings.adding($1, to: $0) }
        }
    }

    private static func stored(in storage: SessionDataStorage) throws -> [GarminSessionSummary] {
        try file(in: storage).value() ?? []
    }

    private static func write(_ outings: [GarminSessionSummary], to storage: SessionDataStorage) {
        file(in: storage).write(outings)
    }
}
