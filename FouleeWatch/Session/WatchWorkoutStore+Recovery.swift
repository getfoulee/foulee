import FouleeDomain
import FouleeHealth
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
    /// the app and lost with it, starts again from here. So do the kilometres
    /// (#1577): the ones already run are not timed again. A swim keeps its
    /// pool, read back from the session.
    ///
    /// No-op unless idle with a session to recover; never prompts. A second
    /// call while the first is at work waits for it and recovers nothing more.
    /// A start under way keeps the wrist (#1554): picked up beside it, the
    /// session would be replaced by the new one with its builder left open.
    /// The wait is `recoveryEnded`'s: it returns after `recoveryDeadline` at
    /// most, with the recovery still at work.
    func recover() async {
        if recovery != nil { return await recoveryEnded() }
        guard case .idle = state, !isStarting else { return }
        #if DEBUG
        // Capture mode (issue #239): nothing reaches HealthKit.
        guard !WatchScreenshotMode.isActive else { return }
        #endif
        guard engine.isAvailable() else { return }
        // The legs an app that died left unsaved (#1715): counted in the
        // outing picked up, and written apart, so that a start waiting for
        // the recovery does not wait for Santé to take them.
        let kept = legArchive.claimKept()
        let pickUp = Task {
            await pickUpSession(counting: kept)
            recovery = nil
        }
        recovery = pickUp
        if !kept.isEmpty {
            Task {
                await pickUp.value
                await saveKeptLegs(kept)
            }
        }
        await recoveryEnded()
    }

    /// Returns once no recovery is at work, so that what follows reads the
    /// state it left (#1554), or after `recoveryDeadline`, as on the iPhone
    /// (ADR 0029, D3): a HealthKit that never answers held « Démarrage… » on
    /// screen for good, and refused every start after it. A recovery given
    /// up on is waited for by nobody after that; what it finds in the end is
    /// `pickUpSession`'s to settle.
    func recoveryEnded() async {
        guard let recovery, !recovery.isCancelled else { return }
        let ended: Void? = await FouleeLog.session.fallback("reprise de la séance au lancement") {
            try await bounded(Self.recoveryDeadline) { await recovery.value }
        }
        if ended == nil { recovery.cancel() }
    }

    private func pickUpSession(counting kept: [UnsavedLegRecord]) async {
        // Nothing is swept on the wrist: a session HealthKit cannot tell of
        // is as one that is not there, until the next launch.
        let found = await FouleeLog.session.fallback("séance non retrouvée") { try await engine.recoverSession(self) }
        guard let recovered = found.flatMap(\.self) else { return }
        // Given up on (`recoveryEnded`): the wrist may be taken since.
        if Task.isCancelled, !isFree { return await settleLate(recovered) }
        var earlier: [WatchWorkoutSegment] = []
        if let leg = recovered.leg {
            let saved = await legArchive.saved(leg.outingID) ?? []
            let unsaved = kept.filter { $0.outingID == leg.outingID && !$0.isSaved(among: saved) }.map(\.segment)
            earlier = (saved + unsaved).sorted { $0.start < $1.start }
        }
        // Read before `adopt`, which clears it for a fresh session.
        let intervalRun = savedIntervalRun()
        let routinePlan = strength.savedRoutinePlan()
        let savedStrength = strength.savedStrength()
        // Before the session shows, so its first frame says so (#1332).
        notice = .resumed
        pool = recovered.pool
        await adopt(
            recovered.handle,
            activity: recovered.activity,
            legStartedAt: recovered.startedAt,
            after: earlier,
            outing: recovered.leg?.outingID ?? UUID(),
            resumingRoute: recovered.leg != nil
        )
        splitRecorder = SplitRecorder(resuming: true)
        let now = date.now
        // The builder's clock is the truth: whatever it has not counted since
        // the leg began was paused.
        leg.clock = SessionClock(
            startedAt: recovered.startedAt, elapsed: recovered.elapsed, at: now, isPaused: recovered.isPaused
        )
        // Its place in the outing, from its own stamp: the legs read back
        // may not be all of those before it.
        leg.index = recovered.leg?.index ?? 0
        // Whether by hand or by a ride's stop is lost with the app: the GPS
        // stays as a ride's resume needs it, the barometer is closed.
        if recovered.isPaused {
            detection.stop()
            climb.setPaused(true)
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
        // The rule counted from the leg's start, or the stage's: the first
        // tick would pause a ride on the move before its GPS is back (#1773).
        if !recovered.isPaused { autoPause?.restart() }
        strength.restore(
            startedAt: recovered.startedAt, sets: recovered.segments, plan: routinePlan, saved: savedStrength
        )
        intervals = intervalRun
        saveIntervals()
        refreshActivityTotals(at: now)
        FouleeLog.session.notice("séance reprise, \(earlier.count, privacy: .public) jambe(s) avant")
    }

    /// Nothing holds the wrist: no session, and no start asking for one.
    private var isFree: Bool {
        if case .idle = state { !isStarting } else { false }
    }

    /// A session found after its recovery was given up on, the wrist taken
    /// since. The one the start opened meanwhile is left alone. One from
    /// before it is saved as it stands: picked up, it would replace the
    /// session in flight, and left alone, no screen would ever stop it.
    private func settleLate(_ recovered: RecoveredWorkoutSession) async {
        if case .active = state, recovered.startedAt >= leg.startedAt { return }
        FouleeLog.session.error("séance retrouvée après le délai : enregistrée, non reprise")
        let end = date.now
        _ = await FouleeLog.session.fallback("enregistrement de la séance retrouvée après le délai") {
            try await bounded(Self.saveDeadline) { try await recovered.handle.finish(at: end, route: []) }
        }
    }
}
