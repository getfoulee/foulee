import FouleeDomain
import FouleeHealth
import Foundation
@preconcurrency import HealthKit
import WidgetKit

/// What a session starts with (#1073): the sport alone, or with what comes
/// with it — an interval plan, a routine, a first set, a pool.
nonisolated enum WatchStartRequest: Sendable {
    case plain(SessionActivity)
    case intervals(SessionActivity, IntervalPlan)
    case routine(Routine)
    case strength(SessionActivity, opening: StrengthSetDetails?)
    case swim(SessionActivity, PoolLength)

    var activity: SessionActivity {
        switch self {
        case .plain(let activity), .intervals(let activity, _), .strength(let activity, _), .swim(let activity, _): activity
        case .routine(let routine): routine.activity
        }
    }
}

extension WatchWorkoutStore {
    /// The one way the watch's screens start a session (#1073). A second
    /// request while the first is still asking Santé is dropped: two taps
    /// would otherwise open two sessions. A request during a recovery waits
    /// for it, `recoveryDeadline` at most, and is dropped when a session was
    /// picked up (#1554). What
    /// comes with the sport (a plan, a routine, a first set) is applied only
    /// to the session this request opened: after a start that failed, it
    /// would change the sets kept from the session before.
    func start(_ request: WatchStartRequest) async {
        guard case .idle = state, !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        await recoveryEnded()
        guard case .idle = state else { return }
        // It becomes the one « Démarrer » starts next (#743).
        recordsStart(request.activity, date.now)
        switch request {
        case .plain(let activity):
            await start(activity: activity)
        case .swim(let activity, let pool):
            await start(activity: activity, pool: pool)
        case .intervals(let activity, let plan):
            if await start(activity: activity) { startIntervals(plan) }
        case .routine(let routine):
            if await start(activity: routine.activity) { startRoutine(routine) }
        case .strength(let activity, let opening):
            if await start(activity: activity), let opening { openStrength(with: opening) }
        }
    }

    /// Opens the first leg of a new outing, once Santé said yes. Here rather
    /// than in `WatchWorkoutStore.swift`, which had reached the 500 lines
    /// SwiftLint allows. Answers whether the session is open.
    func beginSession(activity: SessionActivity) async -> Bool {
        let now = date.now
        outingID = UUID()
        let leg = OutingLeg(outingID: outingID, index: 0)
        traces.start(activity: activity, at: now)
        let handle = await runOrTrap("ouverture de la séance", as: .start, isOuting: activity.sport.descriptor.isOuting) {
            try await engine.startSession(of: activity, at: now, leg: leg, delegate: self, pool: pool)
        }
        guard let handle else { return false }
        await adopt(handle, activity: activity, legStartedAt: now, after: [])
        if activity == .triathlon { enter(.swim, at: now) }
        return true
    }
}

/// The sport last started on the wrist.
enum LastSportRecord {
    /// Remembers a sport started on the wrist, in the App Group beside the
    /// phone's payload, and sends it to the iPhone so that its « Démarrer »
    /// offers the same sport (#830).
    static func record(
        of activity: SessionActivity,
        at date: Date,
        in defaults: UserDefaults = WatchSyncStore.sharedDefaults,
        sending send: (LastSport) -> Void = LastSportTransfer.send
    ) {
        let last = LastSport(activity, at: date)
        LastSportPreference.write(last, to: defaults)
        send(last)
        // The watch face's « Démarrer » names it now (#1050).
        WidgetCenter.shared.reloadTimelines(ofKind: WatchComplicationKind.start)
    }
}
