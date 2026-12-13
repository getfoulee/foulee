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
///
/// The list is decoded once and kept with the bytes it came from (#1041):
/// the Bilan and the session detail read it for every row, and up to 1 000
/// details decoded each time made scrolling stutter. The bytes compared
/// tell a list written since, here or in a test's own defaults.
nonisolated enum SessionDetailStore {
    private static let key = "watch.sessionDetails"
    /// A copy of a list that would not decode (#1011), kept for a later
    /// version to read rather than lost.
    static let unreadableKey = "watch.sessionDetails.unreadable"
    private static let decoded = OSAllocatedUnfairLock<Decoded?>(initialState: nil)

    private struct Decoded {
        var data: Data
        var details: [SessionDetail]
    }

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

    /// Forgets the details of `legs` (#1048): the session they belong to was
    /// deleted.
    static func remove(_ legs: [OutingLeg], from defaults: UserDefaults = .standard) {
        update(defaults) { $0.filter { !legs.contains($0.leg) } }
    }

    /// The details of the workouts of an outing, first leg first.
    static func details(of legs: [OutingLeg], in defaults: UserDefaults = .standard) -> [SessionDetail] {
        SessionDetails.details(of: legs, in: all(in: defaults))
    }

    /// Every detail kept, newest first: the progress reads them all (#885).
    static func all(in defaults: UserDefaults = .standard) -> [SessionDetail] {
        decoded.withLockUnchecked { read(from: defaults, kept: &$0) }
    }

    /// Writes what `change` makes of the list kept — **only when that list
    /// was read** (#1011). A list that will not decode, after a change to
    /// `SessionDetail` say, would otherwise be replaced by the new detail
    /// alone, and every session's sets lost: it stays as it is, copied aside,
    /// and the new detail is dropped. Nothing is written when nothing
    /// changed (#1041): Santé's details are offered again at every read.
    private static func update(_ defaults: UserDefaults, _ change: ([SessionDetail]) -> [SessionDetail]) {
        decoded.withLockUnchecked { kept in
            switch stored(in: defaults, kept: &kept) {
            case .success(let details):
                let changed = change(details)
                guard changed != details else { return }
                write(changed, to: defaults)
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

    /// The list kept, decoded only when its bytes changed since the last
    /// decoding.
    private static func stored(in defaults: UserDefaults, kept: inout Decoded?) -> Result<[SessionDetail], any Error> {
        guard let data = defaults.data(forKey: key) else { return .success([]) }
        if let kept, kept.data == data { return .success(kept.details) }
        return Result {
            let details = try JSONDecoder().decode([SessionDetail].self, from: data)
            kept = Decoded(data: data, details: details)
            return details
        }
    }

    /// The list kept, empty when it will not decode: a screen shows nothing
    /// rather than fail.
    private static func read(from defaults: UserDefaults, kept: inout Decoded?) -> [SessionDetail] {
        (try? stored(in: defaults, kept: &kept).get()) ?? []
    }

    private static func write(_ details: [SessionDetail], to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(details) else { return }
        defaults.set(data, forKey: key)
    }
}
