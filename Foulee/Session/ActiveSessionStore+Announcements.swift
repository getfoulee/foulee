import FouleeDomain
import Foundation

/// What the phone says aloud during its own session (#1143), behind
/// « Annoncer les kilomètres et les étapes »: each kilometre, the pause and the
/// resume, in the words the watch uses. The watch never speaks for a phone
/// session (it is then only a remote), so the two never talk over each other.
extension ActiveSessionStore {
    /// Records the outing's counters and announces a kilometre just crossed.
    func noteKilometres(of session: SessionRecord) {
        // The live pace takes the same readings (#1211).
        paceEstimator.record(MovementSample(date: date.now, distanceMeters: session.distanceMeters))
        recentPace = paceEstimator.pace(at: date.now).map { session.activity.quantised(pace: $0) }
        guard var recorder = splitRecorder else { return }
        let crossed = recorder.splits.count
        recorder.record(
            distanceMeters: session.distanceMeters,
            elapsed: session.elapsed,
            steps: session.steps,
            activity: session.activity
        )
        splitRecorder = recorder
        guard recorder.splits.count > crossed, let latest = recorder.splits.last else { return }
        announce(latest.announcement)
    }

    func announce(_ text: String) {
        guard speech.isEnabled() else { return }
        Task { [speech] in await speech.say(text) }
    }
}
