@preconcurrency import CoreLocation
import FouleeDomain
import FouleeHealth
import Foundation

/// A leg whose session a change of sport ended without its workout reaching
/// Santé (#1576): its builder, the boundary the leg ends at, and what is kept
/// of it on disk (#1715).
struct UnsavedLeg {
    let handle: WorkoutSessionHandle
    let end: Date
    let record: UnsavedLegRecord
}

/// The legs of an outing outside the store's memory: those Santé holds, read
/// back (#554), and those it has not taken, kept on disk until it has
/// (#1715).
///
/// A file per unsaved leg, in the app's own container
/// (`OutingJournal.watch`), written with `FileProtection`'s class: the
/// outing's identifier, the leg's index, its sport, its dates and its
/// figures. No position. Removed once Santé has the leg.
final class WatchLegArchive {
    /// The legs Santé holds for an outing; `nil` when it cannot be read.
    let saved: @MainActor (_ outingID: UUID) async -> [WatchWorkoutSegment]?
    /// `nil` in a test that is not about the disk.
    private let journal: OutingJournal?
    /// The kept legs a launch already took in charge in this process.
    private var claimed: Set<OutingLeg> = []

    init(saved: @escaping @MainActor (UUID) async -> [WatchWorkoutSegment]?, journal: OutingJournal?) {
        self.saved = saved
        self.journal = journal
    }

    func keep(_ record: UnsavedLegRecord) {
        journal?.keepUnsavedLeg(record)
    }

    func forget(_ leg: OutingLeg) {
        journal?.forgetUnsavedLeg(leg)
    }

    /// The legs on disk that no launch took in charge yet, taken in charge:
    /// two launch signals never write the same leg twice.
    func claimKept() -> [UnsavedLegRecord] {
        let kept = (journal?.unsavedLegs() ?? []).filter { !claimed.contains($0.leg) }
        claimed.formUnion(kept.map(\.leg))
        return kept
    }
}

nonisolated extension OutingJournal {
    /// The watch's journal, in the app's own container.
    static var watch: OutingJournal {
        OutingJournal(directory: URL.applicationSupportDirectory.appending(path: "OutingJournal", directoryHint: .isDirectory))
    }
}

extension WatchWorkoutStore {
    /// Saves the legs a change of sport left unsaved, oldest first, when the
    /// outing ends. One that Santé still refuses stays, with those after it,
    /// for « Réessayer ». One whose save was given up on and landed since is
    /// only forgotten: a second save on the same builder would fail for good,
    /// with the leg in Santé all along.
    func saveUnsavedLegs(route: [CLLocation]) async throws {
        while let leg = unsavedLegs.first {
            if await !isInSante(legEndingAt: leg.end) {
                try await bounded(Self.saveDeadline) { try await leg.handle.finishEnded(at: leg.end, route: route) }
            }
            legArchive.forget(leg.record.leg)
            unsavedLegs.removeFirst()
        }
    }

    /// Whether Santé holds a leg of this outing that ends at `end`; `false`
    /// when it cannot be asked.
    func isInSante(legEndingAt end: Date) async -> Bool {
        await santeLegs(of: outingID)?.holdsLeg(endingAt: end) ?? false
    }

    /// The legs Santé holds for `outing`; `nil` when it does not answer
    /// within `sideDeadline`, or cannot be read.
    private func santeLegs(of outing: UUID) async -> [WatchWorkoutSegment]? {
        let read = await FouleeLog.session.fallback("relecture des jambes de la sortie dans Santé") { [legArchive] in
            try await bounded(Self.sideDeadline) { await legArchive.saved(outing) }
        }
        return read.flatMap(\.self)
    }

    /// Writes the legs a launch found on disk (#1715): the app that kept
    /// them is gone, and their builders with it. One Santé took after all is
    /// only forgotten. One Santé cannot be asked about, or refuses, stays on
    /// disk for the next launch.
    func saveKeptLegs(_ kept: [UnsavedLegRecord]) async {
        for record in kept {
            guard let saved = await santeLegs(of: record.outingID) else { continue }
            if !record.isSaved(among: saved) {
                let written: Void? = await FouleeLog.session.fallback("enregistrement d'une jambe gardée") { [engine] in
                    try await bounded(Self.saveDeadline) { try await engine.saveLeg(record) }
                }
                guard written != nil else { continue }
                FouleeLog.session.notice("jambe gardée enregistrée depuis ses chiffres")
            }
            legArchive.forget(record.leg)
        }
    }
}
