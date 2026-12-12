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
    /// A copy of a list that would not decode (#1011), kept for a later
    /// version to read rather than lost.
    static let unreadableKey = "watch.sessionDetails.unreadable"
    private static let lock = OSAllocatedUnfairLock<Void>()

    /// Keeps `detail`, replacing an earlier one of the same leg.
    static func add(_ detail: SessionDetail, to defaults: UserDefaults = .standard) {
        update(defaults) { SessionDetails.adding(detail, to: $0) }
    }

    /// The details found on workouts read from Santé (#995), kept where the
    /// watch's transfer never arrived; the ones already kept stay.
    static func addMissing(_ found: [SessionDetail], to defaults: UserDefaults = .standard) {
        guard !found.isEmpty else { return }
        update(defaults) { SessionDetails.addingMissing(found, to: $0) }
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

    /// Writes what `change` makes of the list kept — **only when that list
    /// was read** (#1011). A list that will not decode, after a change to
    /// `SessionDetail` say, would otherwise be replaced by the new detail
    /// alone, and every session's sets lost: it stays as it is, copied aside,
    /// and the new detail is dropped.
    private static func update(_ defaults: UserDefaults, _ change: ([SessionDetail]) -> [SessionDetail]) {
        lock.withLockUnchecked {
            switch stored(in: defaults) {
            case .success(let details):
                write(change(details), to: defaults)
            case .failure(let error):
                if defaults.data(forKey: unreadableKey) == nil {
                    defaults.set(defaults.data(forKey: key), forKey: unreadableKey)
                }
                FouleeLog.session.error(
                    "détails de séance illisibles, rien n'est réécrit : \(error.localizedDescription, privacy: .public)"
                )
            }
        }
    }

    private static func stored(in defaults: UserDefaults) -> Result<[SessionDetail], any Error> {
        guard let data = defaults.data(forKey: key) else { return .success([]) }
        return Result { try JSONDecoder().decode([SessionDetail].self, from: data) }
    }

    /// The list kept, empty when it will not decode: a screen shows nothing
    /// rather than fail.
    private static func read(from defaults: UserDefaults) -> [SessionDetail] {
        (try? stored(in: defaults).get()) ?? []
    }

    private static func write(_ details: [SessionDetail], to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(details) else { return }
        defaults.set(data, forKey: key)
    }
}
