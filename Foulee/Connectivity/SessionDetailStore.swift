import FouleeDomain
import Foundation
import os

/// The sets and interval steps the watch sent for each session (#881): what
/// Santé cannot keep. The rules are `SessionDetails`; this only keeps the
/// list.
///
/// **A file of the app's own container** (`SessionDataStorage`), written
/// with `FileProtection`: no other process reads it, nothing leaves the
/// device. Up to v1.74.1 the list was in `UserDefaults.standard` under `key`,
/// and `SessionDataFile` brings it over.
///
/// Behind a lock: WatchConnectivity delivers on its own queue while the
/// detail screen reads.
///
/// The list is decoded once and kept (#1041): the Bilan and the session
/// detail read it for every row, and up to 1 000 details read from disk and
/// decoded each time made scrolling stutter. Only this store writes the
/// file, so the list kept stands until the next write; while the old key is
/// still there, the bytes compared tell a list written since.
///
/// A file that is there and cannot be read is not an empty list (#1705):
/// nothing is kept from that read and nothing is written after it, and the
/// next read tries the file again.
nonisolated enum SessionDetailStore {
    private static let key = "watch.sessionDetails"
    /// A copy of a list under the old key that would not decode (#1011),
    /// kept for a later version to read rather than lost.
    static let unreadableKey = "watch.sessionDetails.unreadable"
    private static let decoded = OSAllocatedUnfairLock<Decoded?>(initialState: nil)

    private struct Decoded {
        var file: URL
        var data: Data?
        var details: [SessionDetail]
    }

    /// Keeps `detail`, replacing an earlier one of the same leg.
    static func add(_ detail: SessionDetail, to storage: SessionDataStorage = .app) {
        update(storage) { SessionDetails.adding(detail, to: $0) }
    }

    /// The details found on workouts read from Santé (#995), kept where the
    /// watch's transfer never arrived; the ones already kept stay.
    static func addMissing(_ found: [SessionDetail], to storage: SessionDataStorage = .app) {
        guard !found.isEmpty else { return }
        update(storage) { SessionDetails.addingMissing(found, to: $0) }
    }

    /// Forgets the details of `legs` (#1048): the session they belong to was
    /// deleted.
    static func remove(_ legs: [OutingLeg], from storage: SessionDataStorage = .app) {
        update(storage) { $0.filter { !legs.contains($0.leg) } }
    }

    /// The details of the workouts of an outing, first leg first.
    static func details(of legs: [OutingLeg], in storage: SessionDataStorage = .app) -> [SessionDetail] {
        SessionDetails.details(of: legs, in: all(in: storage))
    }

    /// Every detail kept, newest first: the progress reads them all (#885).
    static func all(in storage: SessionDataStorage = .app) -> [SessionDetail] {
        decoded.withLockUnchecked { (try? stored(in: file(in: storage), kept: &$0).get()) ?? [] }
    }

    /// The list's file. A list an older version wrote under the key after
    /// the file wins leg by leg, and the file's other details stay.
    private static func file(in storage: SessionDataStorage) -> SessionDataFile<[SessionDetail]> {
        storage.file("session-details.json", legacyKey: key) { newer, file in
            SessionDetails.addingMissing(file, to: newer)
        }
    }

    /// Writes what `change` makes of the list kept, **only when that list
    /// was read** (#1011). A list that will not decode, after a change to
    /// `SessionDetail` say, would otherwise be replaced by the new detail
    /// alone, and every session's sets lost: it stays as it is, and the new
    /// detail is dropped. Nothing is written when nothing changed (#1041):
    /// Santé's details are offered again at every read.
    private static func update(_ storage: SessionDataStorage, _ change: ([SessionDetail]) -> [SessionDetail]) {
        decoded.withLockUnchecked { kept in
            let file = file(in: storage)
            switch stored(in: file, kept: &kept) {
            case .success(let details):
                let changed = change(details)
                guard changed != details else { return }
                file.write(changed)
                kept = nil
            case .failure(let error):
                if error is DecodingError, !file.isSettled, storage.legacy.object(forKey: unreadableKey) == nil {
                    storage.legacy.set(storage.legacy.object(forKey: key), forKey: unreadableKey)
                }
                FouleeLog.session.error(
                    "détails de séance illisibles, rien n'est réécrit : \(error.localizedDescription, privacy: .public)"
                )
            }
        }
    }

    /// The list kept, read and decoded only when it may have changed since
    /// the last time.
    private static func stored(
        in file: SessionDataFile<[SessionDetail]>,
        kept: inout Decoded?
    ) -> Result<[SessionDetail], any Error> {
        if let kept, kept.file == file.url, file.isSettled { return .success(kept.details) }
        return Result {
            let data = try file.data()
            if let kept, kept.file == file.url, kept.data == data { return kept.details }
            let details = try data.map { try JSONStorage.decode([SessionDetail].self, from: $0) } ?? []
            kept = Decoded(file: file.url, data: data, details: details)
            return details
        }
    }
}
