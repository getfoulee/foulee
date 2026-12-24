import FouleeHealth
import Foundation

/// Pause and resume an outing started on the wrist (issue #384).
///
/// Three things have to stop together, or a pause would lie somewhere:
/// - **HealthKit**: `HKWorkoutSession.pause()` leaves the stretch out of the
///   saved workout's duration;
/// - **the clock**: the leg in flight leaves paused time out of its elapsed, so
///   the outing's totals, its kilometres and its pace all exclude it;
/// - **detection**: standing still at a crossing is not a change of sport, so
///   the classifier is stopped and any queued switch dropped — a pause never
///   cuts a leg.
extension WatchWorkoutStore {
    var isPaused: Bool { pausedSince != nil }

    /// Pause the outing in flight, by hand: the ride's auto-pause keeps out
    /// of it until the wearer resumes (#843). No-op when it is not running.
    func pause() {
        applyPause()
        if isPaused { autoPause?.suspend() }
    }

    /// Resume by hand: a ride's auto-pause waits afresh from now (#843).
    func resume() {
        guard isPaused else { return }
        applyResume()
        if !isPaused { autoPause?.restart(at: date.now) }
    }

    func applyPause() {
        // Not while saving: the outing is already over (issue #380).
        guard case .active = state, pausedSince == nil, !isEnding else { return }
        let now = date.now
        pausedSince = now
        traces.record(.paused(at: now))
        sessionHandle?.pause()
        detection.stop()
        // The dropped change was on screen already: the screen goes back to
        // the sport the leg records, the one Santé receives (#1553).
        pendingSplit = nil
        currentActivity = legActivity
        refreshActivityTotals(at: now)
        Task { await mirrorSwitch() }
    }

    /// Resume where the outing stopped. No-op when it is not paused.
    func applyResume() {
        guard case .active = state, let since = pausedSince else { return }
        let now = date.now
        legPausedDuration += max(0, now.timeIntervalSince(since))
        pausedSince = nil
        traces.record(.resumed(at: now))
        sessionHandle?.resume()
        // From the sport the leg records: the detector ignores a reading equal
        // to its starting sport, so any other start could never be corrected.
        beginActivityDetection(from: legActivity)
        refreshActivityTotals(at: now)
        Task { await mirrorSwitch() }
    }

    /// Hands a pause that landed during a change of sport to the leg the
    /// change opened: `next` is paused in HealthKit, and the leg's clock
    /// stands still from the pause, or from its start if that came later.
    /// A pause that also ended meanwhile is time the new leg leaves out, and
    /// its resume started the detection from the closed leg's sport: it
    /// starts over from the sport recorded now. Without a pause, the leg
    /// starts with nothing paused.
    func carryPause(to next: WorkoutSessionHandle?, pausedBefore: TimeInterval) {
        legPausedDuration = max(0, legPausedDuration - pausedBefore)
        if let since = pausedSince {
            pausedSince = max(since, legStartedAt)
            next?.pause()
            // The screen names the sport the paused leg records (#1553).
            currentActivity = legActivity
            refreshActivityTotals(at: date.now)
        } else if legPausedDuration > 0 {
            beginActivityDetection(from: legActivity)
            refreshActivityTotals(at: date.now)
        }
    }

    /// A new leg, or a new outing, starts with nothing paused.
    func resetPause() {
        legPausedDuration = 0
        pausedSince = nil
    }
}
