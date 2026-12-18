import FouleeDomain
import Foundation

/// « Garder » and « Détection auto » in Contrôles (#1329, ADR 0002 D12).
///
/// The detection is silent by design, and it reads a slow jog as a walk: the
/// wearer could only watch the portion go into Santé as the wrong sport.
/// Keeping the sport hands the decision back to them for the rest of the
/// outing.
extension WatchWorkoutStore {
    /// What Contrôles offers; `nil` for a sport that never switches by itself.
    var gaitDetection: GaitDetection? {
        guard legActivity.sport.descriptor.followsGaitChanges else { return nil }
        return keepsSport ? .kept(legActivity) : .automatic(recording: legActivity)
    }

    /// Keep the sport the leg in flight is recorded as, until the end.
    ///
    /// A change waiting to be recorded is dropped, and the screen goes back to
    /// the sport kept: « Garder : Course » while the watch says « Marche »
    /// means the run. Not while a change of sport is being written — the leg
    /// it keeps would be the one closing.
    func keepSport() {
        guard case .active = state, gaitDetection == .automatic(recording: legActivity),
              legChange == nil, !isEnding
        else { return }
        keepsSport = true
        pendingSplit = nil
        currentActivity = legActivity
        FouleeLog.detection.notice("sport gardé : \(self.legActivity.label, privacy: .public)")
        refreshActivityTotals(at: date.now)
    }

    /// Let the watch follow the pace again, from now: the detector starts over
    /// from the sport kept, so no boundary is ever dated inside the stretch
    /// the wearer kept. A paused outing starts detecting when it resumes.
    func detectSportAgain() {
        guard case .active = state, keepsSport, !isEnding else { return }
        keepsSport = false
        FouleeLog.detection.notice("détection auto rétablie")
        if pausedSince == nil { beginActivityDetection(from: legActivity) }
        refreshActivityTotals(at: date.now)
    }
}
