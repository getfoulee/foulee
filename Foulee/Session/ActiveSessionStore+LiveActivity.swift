@preconcurrency import ActivityKit
import FouleeDomain
import FouleeLiveActivityModel
import Foundation

// MARK: - Live Activity

/// Everything the Lock Screen is told goes through `SessionLiveActivity`, one
/// message at a time (#784).
extension ActiveSessionStore {
    /// The Live Activity of an outing taken back after a relaunch. The one
    /// still on the Lock Screen is kept and told where the outing stands: iOS
    /// refuses a request made in the background, so ending it first would
    /// leave the Lock Screen without the outing. Without one, it is requested.
    /// Returns the handle the store keeps, `nil` when there is no activity.
    func resumedLiveActivity(for session: SessionRecord, isPaused: Bool, minutesGoal: Int) -> SessionLiveActivity? {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return nil }
        // The mirror's activities name no sport; the iPhone's outing names its own.
        let own = Activity<SessionActivityAttributes>.activities.filter {
            $0.attributes.activity == session.activity && $0.activityState != .ended && $0.activityState != .dismissed
        }
        guard let kept = own.first else {
            return requestLiveActivity(for: session, isPaused: isPaused, minutesGoal: minutesGoal)
        }
        for extra in own.dropFirst() {
            Task { await extra.end(nil, dismissalPolicy: .immediate) }
        }
        let resumed = SessionLiveActivity(kept, startedAt: date.now)
        resumed.tell(liveActivityContent(for: session, isPaused: isPaused), at: date.now)
        return resumed
    }

    /// Requests the Live Activity of `session`, the outing in `state`: its
    /// first content is where the outing stands, 0:00 at a start. Returns the
    /// handle the store keeps, `nil` when iOS gave no activity.
    func requestLiveActivity(
        for session: SessionRecord,
        isPaused: Bool = false,
        minutesGoal: Int,
        minutesBefore: Int = 0
    ) -> SessionLiveActivity? {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return nil }
        // A crash/force-quit mid-walk can leave a stray activity behind; end
        // it before requesting so the Lock Screen never shows two walks. Also
        // the second of the two places that clear an activity left in flight
        // by a previous *build*, reachable only while the attributes still
        // decode last version's payload (`SessionActivityAttributes.init(from:)`).
        for stray in Activity<SessionActivityAttributes>.activities {
            Task { await stray.end(nil, dismissalPolicy: .immediate) }
        }
        let attributes = liveActivityAttributes(minutesGoal: minutesGoal, minutesBefore: minutesBefore)
        let content = liveActivityContent(for: session, isPaused: isPaused)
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
            return SessionLiveActivity(activity, startedAt: date.now)
        } catch {
            FouleeLog.liveActivity.error(
                "Activity.request a échoué : \(error.localizedDescription, privacy: .public)"
            )
            return nil
        }
    }

    /// A change of phase, told at once, after what was told before it.
    func tellLiveActivity(session: SessionRecord, isPaused: Bool) {
        liveActivity?.tell(liveActivityContent(for: session, isPaused: isPaused), at: date.now)
    }

    /// The figures of the session under way, retold at most every ten seconds
    /// when they move and every five minutes when they do not, which pushes
    /// the stale date back. Called on every tick of the clock.
    func tellLiveActivityIfDue(session: SessionRecord) {
        liveActivity?.tellIfDue(at: date.now) { liveActivityContent(for: session, isPaused: false) }
    }

    /// Ends `liveActivity`, the handle the store just let go of, on the
    /// figures of `session`.
    func endLiveActivity(_ liveActivity: SessionLiveActivity?, with session: SessionRecord) async {
        guard let liveActivity else { return }
        let content = ActivityContent(state: activityState(for: session, isPaused: true), staleDate: nil)
        // ActivityKit may never answer: the end is asked for either way.
        _ = await inTime(Self.sideDeadline, "fin de l'activité en direct") { @MainActor in
            await liveActivity.end(with: content)
        }
    }

    /// A running outing goes stale when nothing is told for ten minutes, the
    /// app gone, and the Lock Screen then says so. A paused one never does:
    /// its figures are frozen by nature, and « Reprendre » has to stay.
    private func liveActivityContent(for session: SessionRecord, isPaused: Bool) -> ActivityContent<SessionActivityState> {
        ActivityContent(state: activityState(for: session, isPaused: isPaused), staleDate: isPaused ? nil : nextStaleDate())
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
