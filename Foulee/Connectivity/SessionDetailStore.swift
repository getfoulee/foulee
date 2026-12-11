import FouleeDomain
import Foundation
import os

/// The sets and interval steps the watch sent for each session (#881): what
/// Santé cannot keep. The rules are `SessionDetails`; this only keeps the
/// list.
///
/// **In `UserDefaults.standard`**, like `GarminPendingOutingStore`: no other
/// process reads it, and the App Group holds only what the widgets and the
/// complications read (#871). Nothing leaves the device.
///
/// Behind a lock: WatchConnectivity delivers on its own queue while the
/// detail screen reads.
nonisolated enum SessionDetailStore {
    private static let key = "watch.sessionDetails"
    private static let lock = OSAllocatedUnfairLock<Void>()

    /// Keeps `detail`, replacing an earlier one of the same leg.
    static func add(_ detail: SessionDetail, to defaults: UserDefaults = .standard) {
        lock.withLockUnchecked {
            write(SessionDetails.adding(detail, to: read(from: defaults)), to: defaults)
        }
    }

    /// The details found on workouts read from Santé (#995), kept where the
    /// watch's transfer never arrived; the ones already kept stay.
    static func addMissing(_ found: [SessionDetail], to defaults: UserDefaults = .standard) {
        guard !found.isEmpty else { return }
        lock.withLockUnchecked {
            write(SessionDetails.addingMissing(found, to: read(from: defaults)), to: defaults)
        }
    }

    /// The details of the workouts of an outing, first leg first.
    static func details(of legs: [OutingLeg], in defaults: UserDefaults = .standard) -> [SessionDetail] {
        lock.withLockUnchecked {
            SessionDetails.details(of: legs, in: read(from: defaults))
        }
    }

    /// Every detail kept, newest first: the progress reads them all (#885).
    static func all(in defaults: UserDefaults = .standard) -> [SessionDetail] {
        lock.withLockUnchecked { read(from: defaults) }
    }

    private static func read(from defaults: UserDefaults) -> [SessionDetail] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([SessionDetail].self, from: data)) ?? []
    }

    private static func write(_ details: [SessionDetail], to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(details) else { return }
        defaults.set(data, forKey: key)
    }
}
