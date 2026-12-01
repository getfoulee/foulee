import FouleeDomain
import FouleeHealth
import Foundation

/// A triathlon's stage, and when it began (#754).
nonisolated struct TriathlonProgress: Equatable, Sendable {
    var stage: TriathlonStage
    var since: Date
}

/// A triathlon on the wrist (#754): one `swimBikeRun` session, and inside it
/// a swim, a transition, a ride, a transition and a run.
///
/// Unlike a walk that turns into a run, nothing here opens a second workout:
/// « Suivant » ends the activity in flight and begins the next one in the same
/// session, so Santé keeps one triathlon with its disciplines inside it. The
/// screen names and measures the discipline in flight — its speed, its pace,
/// the water lock, the pause at a ride's stops — while the distance is the
/// whole race's, every discipline's added.
extension WatchWorkoutStore {
    /// Move to `stage` at `date`. `beginning` is false for a triathlon picked
    /// up after a relaunch, whose stage HealthKit already began.
    func enter(_ stage: TriathlonStage, at date: Date, beginning: Bool = true) {
        if beginning {
            sessionHandle?.beginActivity(WorkoutEngine.configuration(for: stage), date)
        }
        triathlon = TriathlonProgress(stage: stage, since: date)
        // A transition keeps showing the discipline it follows.
        if let activity = stage.activity {
            currentActivity = activity
            lockWaterIfSwimming(activity)
        }
        // A pace from the swim must not colour the ride's first speed.
        paceEstimator = PaceEstimator()
        // Only the ride pauses at its stops.
        autoPause = nil
        if stage == .bike { startAutoPause(for: .cycling, at: date) }
        FouleeLog.session.notice("triathlon : \(stage.label, privacy: .public)")
        refreshActivityTotals(at: date)
        Task { await mirrorSwitch() }
    }

    /// « Suivant »: the next stage, from now. A paused triathlon resumes
    /// first — the clock of a stage never starts stopped. No-op on the run.
    func advanceTriathlon() {
        guard case .active = state, !isSaving, let next = triathlon?.stage.next else { return }
        if isPaused { resume() }
        enter(next, at: clock())
    }
}
