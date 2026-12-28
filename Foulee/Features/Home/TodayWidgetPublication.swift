import FouleeDomain
import Foundation

/// What a refresh pass hands to the outside world — the app-group snapshot the
/// widgets read, plus the payload for the Watch — and the per-leg rule that
/// decides it. `TodayStore` gathers the inputs; the projection is pure so the
/// rules are testable without racing on the process-global app group.
nonisolated struct TodayWidgetPublication {
    var snapshot: WidgetSnapshot
    /// Nil when this pass measured no streak.
    var watchPayload: WatchSyncPayload?

    /// What the pass could measure, and what the widget process cannot
    /// re-measure on its own.
    struct Pass {
        /// Whether today's counters were measured (issue #201).
        var isMetricsKnown: Bool
        /// Whether the streak was measured (issue #200).
        var isHistoryKnown: Bool
        /// What the Connect IQ watch measured today.
        var watchFloor: GarminSnapshotOverlay.Contribution?
        /// What the post-walk overlay is holding up.
        var walkFloor: PendingWalkTracker.Floor?
        /// Today's start, on the store's clock (#1075).
        var day: Date
        /// When the pass ran, on the same clock: the date of what it read.
        var now: Date
    }

    /// Project `shown` onto `stored` — the app group as it stands right now.
    ///
    /// `payload` is the Watch payload the store's mirrored preferences make:
    /// the widgets take the hydration prefs and the mode from it, so the two
    /// surfaces switch together.
    ///
    /// Per-leg discipline, same as `HealthWakePass` on the background
    /// path: a leg nobody could read keeps the stored value instead of
    /// publishing a zero. Two legs feed a pass — the history behind the streak
    /// (issue #200) and today's metrics behind the counters (issue #201) — and
    /// each fails on its own. The in-app snapshot may still show the zeros a
    /// failure computed; the error banner explains them. What must never
    /// happen is overwriting a shared value with a number nobody measured.
    init(
        _ shown: TodaySnapshot,
        payload: WatchSyncPayload,
        startActivity: SessionActivity,
        pass: Pass,
        stored: WidgetSnapshot?
    ) {
        // Stale-zeroed first: what carries forward is "the last known values
        // *for today*". A snapshot stamped yesterday knows nothing about
        // today, so it contributes zeros rather than resurrecting yesterday's
        // totals under today's stamp (issues #144, #152).
        let carried = stored?.zeroedIfStale(today: pass.day)
        var published = WidgetSnapshot(
            steps: shown.steps,
            stepsGoal: shown.stepsGoal,
            minutes: shown.minutes,
            minutesGoal: shown.minutesGoal,
            distanceKm: shown.distanceKm,
            calories: shown.calories,
            streak: shown.streak,
            // Water intake is owned by the hydration flow, never measured by a
            // refresh pass — always carried forward so this full rewrite
            // doesn't reset the ring, whichever leg failed.
            waterML: carried?.waterML ?? 0,
            waterGoalML: payload.hydrationGoalML,
            hydrationEnabled: payload.hydrationEnabled,
            hydrationGlassML: payload.hydrationGlassML,
            // Never carried forward from `stored`, unlike the counters below:
            // the mode is a preference the store mirrors, not a leg that can
            // fail to be measured. It rides the same pass as the Watch payload,
            // so the two surfaces switch glyph together.
            activityMode: payload.activityMode,
            // At least that long when Santé shares only part of the history
            // (#1149): no widget states it as exact.
            streakIsAtLeast: shown.streakLimit.isAtLeast,
            // « Ta journée » says what the home's top card says (#1216).
            walkWindowMinutes: shown.walkWindowMinutes,
            weatherText: shown.weatherText,
            weatherSky: shown.weather.isAvailable ? shown.weather.sky : nil,
            startActivity: startActivity,
            // The counters' date is this pass's when it read them, the stored
            // one when it carries them forward below.
            writtenAt: pass.isMetricsKnown ? pass.now : carried?.writtenAt,
            weatherAt: shown.weather.isAvailable ? pass.now : nil,
            walkWindowEndMinutes: shown.walkWindowEnd?.rawMinutes,
            activeDays: payload.activeDays,
            pause: payload.pause
        )
        if let carried {
            // Field-by-field commits, mirroring the background path's `if let`.
            // With nothing stored (first install) the computed zeros go out
            // anyway: they can't overwrite a value anyone measured.
            // The post-walk overlay rides this leg too, so a refused read
            // doesn't republish it — the refresh that ended the walk already
            // wrote it to the app group, and the next pass restores it.
            if !pass.isMetricsKnown {
                published.steps = carried.steps
                published.minutes = carried.minutes
                published.distanceKm = carried.distanceKm
                published.calories = carried.calories
            }
            if !pass.isHistoryKnown {
                (published.streak, published.streakIsAtLeast) = (carried.streak, carried.streakIsAtLeast)
            }
        }
        // The streak's day is this pass's when it counted it, the stored one
        // when it carries the streak forward.
        published.streakDay = pass.isHistoryKnown ? pass.day : stored.flatMap { $0.streakDay ?? $0.day }
        Self.applyFloors(of: pass, to: &published)
        snapshot = published
        // No push at all when the streak is unmeasured: the Watch keeps the
        // last value the phone actually computed, rather than one nobody did.
        // A failed metrics leg doesn't suppress it — the payload carries the
        // streak, the goals and the hydration prefs, no counters at all, so
        // withholding it would only starve the Watch of data that is fine.
        guard pass.isHistoryKnown else { return }
        var sent = payload
        // On the published minutes, not the shown ones: a pass Santé refused
        // would otherwise take back a goal already met (#758).
        sent.goalMetOn = published.isGoalMet ? pass.day : nil
        watchPayload = sent
    }

    /// How much of the counters the widget process cannot re-measure rides
    /// along with them (#214), so it can apply the same `max` the background
    /// path does. It has no way to work this out itself: `GarminSnapshotStore`
    /// lives in the app's own defaults, and the pending walk only in the
    /// store's memory.
    ///
    /// Two contributors, one number per counter. Minutes see the watch only
    /// — the post-walk overlay deliberately never fakes exercise minutes, so
    /// there is nothing of it to carry there.
    ///
    /// Computed unconditionally, unlike the counters: both legs are a
    /// different channel entirely. The watch's arrives over BLE and is read
    /// from local storage, so there is no "unknown" case to carry forward —
    /// `todayOverlay` cannot fail, it answers nil only when nothing speaks
    /// for today — and `GarminSnapshotOverlay.standing` has already dropped a
    /// floor stamped another day; the walk's is the app's own memory.
    /// Gating them on `isMetricsKnown` would blank a floor that is still
    /// perfectly valid whenever Santé was locked.
    ///
    /// Clamped to the counters they accompany, though, which is what keeps
    /// the snapshot internally consistent: on a refused metrics leg with
    /// nothing stored the published counters are zeros (#201), and a floor
    /// left standing above them would let the widget rebuild the watch's day
    /// out of a snapshot the app itself is showing as 0 behind its error
    /// banner. A floor may hold a total up; it may never invent one.
    private static func applyFloors(of pass: Pass, to published: inout WidgetSnapshot) {
        let watch = pass.watchFloor
        let walk = pass.walkFloor
        published.floorSteps = min(max(watch?.steps ?? 0, walk?.steps ?? 0), published.steps)
        published.floorMinutes = min(watch?.activeMinutes ?? 0, published.minutes)
        published.floorDistanceKm = min(max(watch?.distanceKm ?? 0, walk?.distanceKm ?? 0), published.distanceKm)
    }
}

extension TodayWidgetPublication {
    /// Mirror the snapshot into the shared app group and refresh the widgets.
    /// Widgets can't read HealthKit while the phone is locked, so they read
    /// this snapshot instead — which keeps the Lock Screen from dropping to
    /// zero. Then push the phone-computed streak (+ goals) to the watches.
    @MainActor
    func publish(over stored: WidgetSnapshot?) {
        // Nothing new measured, nothing reloaded (#783): the reload budget is
        // spent on figures that changed. The same figures read again are
        // still written, for their dates: a widget's next reload then says
        // « Il y a 2 min », not the age of the first read.
        // Only the widgets that draw what changed (#1585), as in the
        // background.
        let changed = WidgetKind.drawing(changesFrom: stored, to: snapshot)
        SharedStore.write(snapshot)
        reloadWidgets(ofKinds: changed)
        sendToWatch()
    }

    /// Sends the watches the payload alone. The Apple Watch's local HealthKit
    /// only keeps a few days of history, and a Garmin watch has none of it:
    /// neither can recompute long streaks correctly, both just display this
    /// value.
    @MainActor
    func sendToWatch() {
        guard let watchPayload else { return }
        WatchSyncBroadcast.send(watchPayload)
    }
}
