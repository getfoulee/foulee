@preconcurrency import CoreLocation
import FouleeDomain
import FouleeHealth
import Foundation

/// A ride pauses at a stop and resumes on the move (#843).
///
/// The decision is `AutoPauseRule`'s, from the GPS speed; this file feeds it —
/// every fix the route keeps, and every HealthKit batch as a tick, since a
/// rider at rest gets no fix at all — and carries out what it decides through
/// the same pause and resume as the button.
extension WatchWorkoutStore {
    /// Arm the rule for a ride outdoors, unless the iPhone's switch is off.
    func startAutoPause(for activity: SessionActivity, at date: Date) {
        autoPause = activity.sport.descriptor.pausesAtStops && pausesRidesAtStops()
            ? AutoPauseRule(startedAt: date)
            : nil
    }

    /// One fix kept by the route: into the trace, and to the rule.
    func hear(_ fix: CLLocation) {
        trace?.record(.location(at: fix.timestamp, horizontalAccuracy: fix.horizontalAccuracy))
        guard let decision = autoPause?.record(speed: fix.speed, at: date.now) else { return }
        apply(decision)
    }

    /// Whether the ride has stood still long enough to pause.
    func checkAutoPause(at now: Date) {
        guard let decision = autoPause?.check(at: now) else { return }
        apply(decision)
    }

    private func apply(_ decision: AutoPauseRule.Decision) {
        switch decision {
        case .pause:
            FouleeLog.session.info("pause automatique")
            applyPause()
        case .resume:
            FouleeLog.session.info("reprise automatique")
            applyResume()
        }
    }
}
