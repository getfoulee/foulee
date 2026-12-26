import FouleeHealth
import Foundation

/// Pause and resume an outing started on the wrist (issue #384).
///
/// Four things have to stop together, or a pause would lie somewhere:
/// - **HealthKit**: `HKWorkoutSession.pause()` leaves the stretch out of the
///   saved workout's duration;
/// - **the clock**: the leg in flight leaves paused time out of its elapsed, so
///   the outing's totals, its kilometres and its pace all exclude it;
/// - **detection**: standing still at a crossing is not a change of sport, so
///   the classifier is stopped and any queued switch dropped — a pause never
///   cuts a leg;
/// - **the sensors**: the barometer is closed, so the pause climbs nothing,
///   and a pause by hand lowers the GPS and keeps its fixes out of the route.
///   A ride that paused itself keeps the GPS: its resume reads the speed of
///   the fixes that follow (#843).
extension WatchWorkoutStore {
    var isPaused: Bool { leg.clock.isPaused }

    /// Pause the outing in flight, by hand: the ride's auto-pause keeps out
    /// of it until the wearer resumes (#843). No-op when it is not running.
    func pause() {
        applyPause()
        guard isPaused else { return }
        autoPause?.suspend()
        route.setPaused(true)
    }

    /// Resume by hand: a ride's auto-pause waits afresh (#843), from the
    /// first fix of the GPS the pause had lowered.
    func resume() {
        guard isPaused else { return }
        applyResume()
        guard !isPaused else { return }
        autoPause?.restart()
        route.setPaused(false)
    }

    func applyPause() {
        // Not while saving: the outing is already over (issue #380).
        guard case .active = state, !isPaused, !isEnding else { return }
        let now = date.now
        leg.clock.pause(at: now)
        traces.record(.paused(at: now))
        sessionHandle?.pause()
        detection.stop()
        climb.setPaused(true)
        // The dropped change was on screen already: the screen goes back to
        // the sport the leg records, the one Santé receives (#1553). A
        // triathlon's leg records the whole race: its screen keeps the
        // discipline of the stage.
        gait.pause(recording: triathlon == nil ? leg.activity : gait.shown)
        refreshActivityTotals(at: now)
        Task { await mirrorSwitch() }
    }

    /// Resume where the outing stopped. No-op when it is not paused.
    func applyResume() {
        guard case .active = state, isPaused else { return }
        let now = date.now
        leg.clock.resume(at: now)
        traces.record(.resumed(at: now))
        sessionHandle?.resume()
        climb.setPaused(false)
        // From the sport the leg records: the detector ignores a reading equal
        // to its starting sport, so any other start could never be corrected.
        beginActivityDetection(from: leg.activity)
        refreshActivityTotals(at: now)
        Task { await mirrorSwitch() }
    }

    /// Hands a pause that landed during a change of sport to the leg the
    /// change opened, whose clock already carries it (`LegInFlight`): `next`
    /// is paused in HealthKit. A pause that also ended meanwhile started the
    /// detection again from the closed leg's sport: it starts over from the
    /// sport recorded now.
    func carryPause(to next: WorkoutSessionHandle?) {
        if isPaused {
            next?.pause()
            // The screen names the sport the paused leg records (#1553).
            gait.show(leg.activity)
            refreshActivityTotals(at: date.now)
        } else if leg.clock.pausedDuration > 0 {
            beginActivityDetection(from: leg.activity)
            refreshActivityTotals(at: date.now)
        }
    }
}
