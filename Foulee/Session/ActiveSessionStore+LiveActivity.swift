@preconcurrency import ActivityKit
import FouleeDomain
import FouleeLiveActivityModel
import Foundation

// MARK: - Live Activity

/// Everything the Lock Screen is told goes through `SessionLiveActivity`, one
/// message at a time (#784).
extension ActiveSessionStore {
    func startLiveActivity(minutesGoal: Int, minutesBefore: Int = 0) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        // A crash/force-quit mid-walk can leave a stray activity behind; end
        // it before requesting so the Lock Screen never shows two walks. Also
        // the second of the two places that clear an activity left in flight
        // by a previous *build* — see `WalkActivityAttributes.init(from:)` for
        // why that enumeration is only reachable while the attributes still
        // decode last version's payload.
        for stray in Activity<SessionActivityAttributes>.activities {
            Task { await stray.end(nil, dismissalPolicy: .immediate) }
        }
        for stray in Activity<WalkActivityAttributes>.activities {
            Task { await stray.end(nil, dismissalPolicy: .immediate) }
        }
        let attributes = liveActivityAttributes(minutesGoal: minutesGoal, minutesBefore: minutesBefore)
        let state = SessionActivityState(
            timerBasis: date.now,
            pausedAt: nil,
            elapsed: 0,
            steps: 0,
            distanceKm: 0,
            activeCalories: 0
        )
        let content = ActivityContent(state: state, staleDate: nextStaleDate())
        // The failure stays non-fatal — a walk that cannot draw a Live Activity
        // is still a walk, and always was. What changes is that it stops being
        // *invisible* (issue #273): `try?` reported "Live Activities are off in
        // Réglages" and "ActivityKit refused a background request" as the same
        // nil. Issue #275 has to tell those two apart on a real wrist, with no
        // debugger attached, so the reason has to reach the console.
        do {
            let activity = try Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            liveActivity = SessionLiveActivity(activity, startedAt: date.now)
        } catch {
            FouleeLog.liveActivity.error(
                "Activity.request a échoué : \(error.localizedDescription, privacy: .public)"
            )
        }
    }

    /// A change of phase, told at once, after what was told before it.
    func tellLiveActivity(session: SessionRecord, isPaused: Bool) {
        liveActivity?.tell(liveActivityContent(for: session, isPaused: isPaused), at: date.now)
    }

    /// The figures of the session under way, retold at most every ten seconds.
    /// Called on every tick of the clock.
    func tellLiveActivityIfDue(session: SessionRecord) {
        liveActivity?.tellIfDue(at: date.now) { liveActivityContent(for: session, isPaused: false) }
    }

    func endLiveActivity(with session: SessionRecord) async {
        guard let liveActivity else { return }
        self.liveActivity = nil
        await liveActivity.end(
            with: ActivityContent(
                state: activityState(for: session, isPaused: true),
                staleDate: nil
            )
        )
    }

    private func liveActivityContent(for session: SessionRecord, isPaused: Bool) -> ActivityContent<SessionActivityState> {
        ActivityContent(state: activityState(for: session, isPaused: isPaused), staleDate: nextStaleDate())
    }
}

// MARK: - Pause from the Lock Screen

/// « Pause » / « Reprendre » from the Live Activity, Siri or Raccourcis
/// (#1317), through `OutingPauseControl`: the same `pause()` and `resume()`
/// as the outing's own buttons, so the wrist, the voice and the Lock Screen
/// are told as they are from there.
extension ActiveSessionStore: PausableOuting {
    func setPaused(_ paused: Bool) async -> OutingPauseOutcome? {
        switch (state, paused) {
        case (.active, true):
            await pause()
            return .changed
        case (.paused, false):
            resume()
            return .changed
        case (.active, false), (.paused, true):
            return .unchanged
        default:
            return nil
        }
    }
}
