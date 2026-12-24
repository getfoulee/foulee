import FouleeDomain
import FouleeHealth
import Foundation

/// What the end of an outing leaves to write on its last leg, kept until
/// that leg is saved: « Réessayer » ends it at the same instant, however
/// late it is touched.
struct OutingClosing {
    /// When the outing ended: at « Arrêter », or when its session died.
    let end: Date
    /// The set under way at the end, which is a set (#1004).
    let closedSet: StrengthSet?
    /// The sets or interval steps sent to the iPhone (#995).
    let detail: SessionDetail?
    /// Whether the leg already carries the set, the climb and the detail.
    var isWritten = false
}

/// The one way an outing ends (#1575), whether the wearer stops it or its
/// session dies by itself.
extension WatchWorkoutStore {
    /// Stops the sensors, closes the set under way and the leg in flight at
    /// `end`, sends the sets and steps to the iPhone, and returns the
    /// summary's figures.
    func closeOuting(_ live: WatchWorkoutMetrics, at end: Date) -> WatchWorkoutMetrics {
        var metrics = live
        detection.stop()
        route.stop()
        climb.stop()
        traces.finish()
        let closedSet = strength.close(at: end)
        if closedSet != nil { metrics.strength = strength.status(at: end) }
        let detail = sendSessionDetail(endingAt: end)
        closing = OutingClosing(end: end, closedSet: closedSet, detail: detail)
        // Every leg of the outing has an end, and the summary can give each
        // sport its own figures (issue #265).
        finishedLegs.append(leg.segment(endingAt: end))
        metrics.legs = finishedLegs
        metrics.elapsed = WatchActivityTotals.of(finishedLegs, at: end).elapsed
        // No basis: the summary shows the final duration, not a clock that
        // keeps running (issue #266).
        metrics.timerBasis = nil
        return metrics
    }

    /// Writes the last set, the climb and the detail on the leg about to be
    /// saved, once: a retry after a failed save finds them there.
    func writeClosing(on handle: WorkoutSessionHandle) async {
        guard let pending = closing, !pending.isWritten else { return }
        closing?.isWritten = true
        if let set = pending.closedSet { await markSegment(DateInterval(start: set.start, end: set.end)) }
        await stampClimb(on: handle, from: leg.startedAt, to: pending.end)
        await stamp(pending.detail, on: handle)
    }
}
