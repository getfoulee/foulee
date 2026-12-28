import FouleeDomain
import Foundation
import WidgetKit

/// The outings the journal still holds at launch (#1572): one whose save
/// Santé refused, or one a kill left under way with no session to take it
/// back. They are saved here, with no screen.
extension ActiveSessionStore {
    /// Saves each finished outing the journal holds, and forgets the ones
    /// Santé has. One that Santé still refuses, or that cannot be checked
    /// because Santé cannot be read, stays for the next launch.
    func saveKeptOutings() async {
        var landed = false
        for record in journal.unsaved() where await saveKept(record) {
            journal.saved(record)
            landed = true
        }
        guard landed else { return }
        for kind in WidgetKind.activity { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
    }

    /// Whether Santé has `record`: already, from a save that answered after
    /// its deadline, or from the save made here.
    private func saveKept(_ record: SessionRecord) async -> Bool {
        guard let isSaved = await isInSante(record) else { return false }
        if isSaved { return true }
        let route = await journal.route(of: record)
        let saved: Void? = await inTime(Self.saveDeadline, "enregistrement d'une sortie gardée") { [healthWorkouts] in
            try await healthWorkouts.saveWorkout(record, route)
        }
        return saved != nil
    }

    /// Whether Santé already has `record`, from a save that answered after
    /// its deadline; `nil` when Santé cannot be read.
    func isInSante(_ record: SessionRecord) async -> Bool? {
        let daysBack = Int(date.now.timeIntervalSince(record.startedAt) / 86_400) + 2
        let known = await inTime(Self.sideDeadline, "relecture avant d'enregistrer une sortie") { [healthWorkouts] in
            try await healthWorkouts.recentWorkouts(daysBack)
        }
        return known.map { OutingJournal.isSaved(record, among: $0) }
    }
}
