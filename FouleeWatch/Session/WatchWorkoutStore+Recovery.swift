import FouleeDomain
import Foundation

/// A session that outlived the app (issue #554).
///
/// In its own file because `WatchWorkoutStore.swift` is at the 500 lines
/// SwiftLint allows; what is left here is the order things happen in, and
/// every state it sets is the store's own.
extension WatchWorkoutStore {
    /// Pick up the session watchOS kept running while the app was gone,
    /// instead of the second session the wearer would start.
    ///
    /// The outing keeps its identifier, read back from the leg's stamp, so
    /// the next leg joins it in Santé; the legs it saved before are read back
    /// so the screen totals the whole outing, and the route walked so far is
    /// read back from its journal (#1015). The climb of the leg, measured by
    /// the app and lost with it, starts again from here.
    ///
    /// No-op unless idle with a session to recover; never prompts.
    func recover() async {
        guard case .idle = state, !isRecovering else { return }
        #if DEBUG
        // Capture mode (issue #239): nothing reaches HealthKit.
        guard !WatchScreenshotMode.isActive else { return }
        #endif
        guard engine.isAvailable() else { return }
        isRecovering = true
        defer { isRecovering = false }
        guard let recovered = await engine.recoverSession(self) else { return }
        var earlier: [WatchWorkoutSegment] = []
        if let leg = recovered.leg {
            earlier = await savedLegs(leg.outingID)
        }
        // Read before `adopt`, which clears it for a fresh session.
        let intervalRun = savedIntervalRun()
        let routinePlan = strength.savedRoutinePlan()
        let savedStrength = strength.savedStrength()
        // Before the session shows, so its first frame says so (#1332).
        notice = .resumed
        await adopt(
            recovered.handle,
            activity: recovered.activity,
            legStartedAt: recovered.startedAt,
            after: earlier,
            outing: recovered.leg?.outingID ?? UUID(),
            resumingRoute: recovered.leg != nil
        )
        let now = date.now
        // The builder's clock is the truth: whatever it has not counted since
        // the leg began was paused.
        legPausedDuration = max(0, now.timeIntervalSince(recovered.startedAt) - recovered.elapsed)
        if recovered.isPaused {
            pausedSince = now
            detection.stop()
        }
        if recovered.activity == .triathlon {
            // The stage it was at, from the activities begun; dated now, the
            // stage's own start being lost with the app.
            if let stage = TriathlonStage(activitiesBegun: recovered.activitiesBegun) {
                enter(stage, at: now, beginning: false)
            } else {
                enter(.swim, at: now)
            }
        }
        strength.restore(
            startedAt: recovered.startedAt, sets: recovered.segments, plan: routinePlan, saved: savedStrength
        )
        intervals = intervalRun
        saveIntervals()
        refreshActivityTotals(at: now)
        FouleeLog.session.notice("séance reprise, \(earlier.count, privacy: .public) jambe(s) avant")
    }
}
