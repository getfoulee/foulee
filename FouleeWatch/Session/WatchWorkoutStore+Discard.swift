import Foundation

/// « Annuler la séance » (#1047): a session started by mistake leaves
/// nothing behind, neither in Santé nor on the iPhone.
extension WatchWorkoutStore {
    /// The session is being saved or dropped: nothing may change it any more.
    var isEnding: Bool { isSaving || isDiscarding }

    /// Whether the session under way can still be dropped whole: no earlier
    /// leg of it is saved yet (a change between walking and running saves
    /// one).
    var canDiscard: Bool {
        guard case .active = state, !isEnding else { return false }
        return finishedLegs.isEmpty
    }

    /// Drops the workout without saving it, tells the iPhone the session is
    /// over so its mirror lets go, sends no detail, and goes back home.
    func discard() async {
        guard canDiscard else { return }
        isDiscarding = true
        defer { isDiscarding = false }
        await legChange?.value
        guard case .active(var metrics) = state, finishedLegs.isEmpty else { return }
        let end = date.now
        metrics.timerBasis = nil
        await mirrorNow(metrics, at: end, isEnded: true)
        sessionHandle?.discard()
        sessionHandle?.end()
        strength = nil
        saveRoutinePlan()
        reset()
    }
}
