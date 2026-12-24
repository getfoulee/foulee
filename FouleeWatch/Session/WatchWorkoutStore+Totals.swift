import FouleeDomain
import Foundation

extension WatchWorkoutStore {
    /// Name the sport being done and total the **outing** — every leg, not the
    /// one in flight (issue #265).
    func applyOutingTotals(to metrics: inout WatchWorkoutMetrics, at now: Date) {
        let legs = allLegs(at: now)
        metrics.activity = gait.shown
        metrics.legs = legs
        let outing = WatchActivityTotals.of(legs, at: now)
        metrics.elapsed = outing.elapsed
        metrics.steps = outing.steps
        metrics.distanceMeters = outing.distanceMeters
        metrics.activeCalories = outing.activeCalories
        metrics.climbMeters = climb.trail.total.ascent
        metrics.descentMeters = climb.trail.total.descent
        metrics.runs = gait.shown.sport.descriptor.capabilities.contains(.runs) ? climb.runs.runs : nil
        // The instant the clock would have read zero, so the screen can run it
        // on its own between batches (issue #266).
        // None while paused: the clock stands still on `elapsed` (issue #384).
        metrics.timerBasis = isPaused ? nil : now.addingTimeInterval(-outing.elapsed)
        metrics.isPaused = isPaused
        metrics.triathlon = triathlon
        metrics.strength = strength.status(at: now)
        metrics.intervals = intervalStatus(at: now, elapsed: outing.elapsed, distance: outing.distanceMeters)
        metrics.activityTotals = WatchActivityTotals.of(gait.shown, in: legs, at: now)
        metrics.gaitDetection = gaitDetection
        metrics.recentPaceSecondsPerKm = recentPace(at: now)
        // A leg picked up reads zero until its builder's first batch (#1577):
        // the recorder resumes from that batch, where the outing really stands.
        if !(splitRecorder.isResuming && leg.totals == .zero) {
            splitRecorder.record(
                distanceMeters: outing.distanceMeters, elapsed: outing.elapsed, steps: outing.steps, activity: gait.shown
            )
        }
        metrics.splits = splitRecorder.splits
    }
}
