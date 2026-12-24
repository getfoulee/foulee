import FouleeHealth
import FouleeDomain
import Foundation
@preconcurrency import HealthKit
import os
import WidgetKit

/// One-shot guard: the observers must be registered exactly once per process.
/// `bootstrap()` (and thus this closure) runs on every Today-tab appearance,
/// and each run would otherwise `execute` a fresh set of HKObserverQuery on the
/// long-lived live store — stacking observers so a single sample fires the
/// handler N times.
nonisolated private let backgroundObserversStarted = OSAllocatedUnfairLock(initialState: false)

/// Whether the app is in the foreground (#1477). An `HKObserverQuery` fires
/// in the foreground too, and there the home already reads the day and
/// publishes it: the observers then leave the snapshot alone, instead of
/// reading Santé and reloading the widgets a second time for the same batch.
/// Set by `RootView` from the scene phase.
nonisolated enum ForegroundPresence {
    private static let active = OSAllocatedUnfairLock(initialState: false)

    static var isActive: Bool { active.withLock { $0 } }

    static func update(isActive: Bool) {
        active.withLock { $0 = isActive }
    }
}

/// Builds the live `enableBackgroundDelivery` closure: register for Health
/// background updates and, on each wake, refresh the widget snapshot's
/// metrics + reload the widgets — so the rings move during the day even if
/// the user never opens the app. Steps are clamped to hourly by iOS; water
/// and workouts deliver *immediately*, so drinking (even from the watch) or
/// finishing a walk updates the iPhone widgets within seconds. Wired as
/// `HealthMetricsClient.enableBackgroundDelivery`.
/// `nonisolated`, like everything below: the observer handlers and the
/// background wakes run off the main actor.
nonisolated func healthBackgroundDeliveryClosure(store: HKHealthStore) -> @Sendable () async -> Void {
    {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let shouldStart = backgroundObserversStarted.withLock { started -> Bool in
            guard !started else { return false }
            started = true
            return true
        }
        guard shouldStart else { return }
        let deliveries: [(HKSampleType, HKUpdateFrequency)] = [
            (HKQuantityType(.stepCount), .hourly),
            (HKQuantityType(.dietaryWater), .immediate),
            (HKWorkoutType.workoutType(), .immediate)
        ]
        for (type, frequency) in deliveries {
            do {
                try await store.enableBackgroundDelivery(for: type, frequency: frequency)
            } catch {
                FouleeLog.background.error("""
                    observateur \(type.identifier, privacy: .public) : \
                    livraison refusée : \(error.localizedDescription, privacy: .public)
                    """)
            }
            store.execute(backgroundObserver(for: type, store: store))
        }
        FouleeLog.background.info("observateurs Santé enregistrés")
    }
}

/// The observer behind one delivered type: on each wake, refresh the snapshot
/// and, when it changed, reload the widgets that type can move — the water
/// widget for water, the counters and the streak for steps and workouts
/// (#1477, ADR 0031 D6 and D7) — then whatever that type adds (#529, the
/// water reshift). In the foreground the home publishes instead. Every wake is
/// logged under `FouleeLog.background` (#612).
nonisolated private func backgroundObserver(for type: HKSampleType, store: HKHealthStore) -> HKObserverQuery {
    // The type identifier only: never a value, never a sample.
    let name = type.identifier
    let isWater = type == HKQuantityType(.dietaryWater)
    // A workout delivery is the one wake that can have repaired a past
    // day for a Garmin user — see `BackgroundStreakRefresh`.
    let wake: BackgroundStreakRefresh.Wake = type == HKWorkoutType.workoutType() ? .workout : .other
    let widgets = isWater ? [WidgetKind.hydration] : WidgetKind.activity
    return HKObserverQuery(sampleType: type, predicate: nil) { _, completionHandler, error in
        let done = UncheckedSendableBox(completionHandler)
        if let error {
            FouleeLog.background.error(
                "observateur \(name, privacy: .public) : erreur : \(error.localizedDescription, privacy: .public)"
            )
            done.value()
            return
        }
        FouleeLog.background.notice("observateur \(name, privacy: .public) : réveil")
        let start = Date.now
        Task {
            // iOS throttles/stops background delivery if the handler
            // isn't called — `defer` guarantees it on every exit,
            // including task cancellation when the budget runs out.
            defer {
                let seconds = Date.now.timeIntervalSince(start)
                FouleeLog.background.notice(
                    "observateur \(name, privacy: .public) : terminé en \(seconds, format: .fixed(precision: 1), privacy: .public) s"
                )
                done.value()
            }
            if !ForegroundPresence.isActive, await refreshSnapshotMetrics(store: store, wake: wake) {
                for kind in widgets { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
            }
            // An outing that just landed in Santé: announce it (#529).
            if wake == .workout {
                await SessionNotifier().outingsChanged()
            }
            if isWater {
                await reshiftHydrationRemindersIfWaterIncreased(store: store)
            }
        }
    }
}

/// Same snapshot refresh, callable with a standalone store — used by the
/// BGAppRefresh task as an extra wake source between Health deliveries.
/// Whether the snapshot changed.
@discardableResult
nonisolated func refreshWidgetSnapshotFromHealth() async -> Bool {
    guard HKHealthStore.isHealthDataAvailable() else { return false }
    return await refreshSnapshotMetrics(store: HKHealthStore(), wake: .other)
}

/// Overlay today's live sums onto the stored widget snapshot. Skips silently
/// when there's no snapshot yet (first launch publishes one) or a read fails
/// (locked phone — keep the last known values). The streak rides along only
/// when this wake can have changed it (`BackgroundStreakRefresh`). Returns
/// whether the snapshot changed: an identical one is not written again, and
/// nothing needs reloading (#1477, ADR 0031 D6).
@discardableResult
nonisolated private func refreshSnapshotMetrics(store: HKHealthStore, wake: BackgroundStreakRefresh.Wake) async -> Bool {
    guard let stored = SharedStore.read() else { return false }
    let now = Date.now
    let defaults = UserDefaults.standard
    let storedDay = stored.day
    // The goal crossing is judged on a HealthKit-only scale of its own (#189).
    // The shared snapshot's minutes now carry the Connect IQ overlay, so using
    // them here would let a watch total pre-consume the crossing edge — or fire
    // it on minutes HealthKit never measured, for a streak whose history is
    // HealthKit's alone. `nil` (no measurement today: first wake after an
    // install or an update) reads as 0, which at worst buys one extra recompute
    // on the day's first wake.
    let storedMinutes = BackgroundStreakRefresh.lastMeasuredMinutesToday(defaults: defaults, now: now) ?? 0
    // The app's own workout minutes: they add the Garmin outings Santé doesn't
    // have yet (ADR 0009), which the other processes can't read.
    let measured = await HealthKitTodaySums.counters(store: store) { try await todayWorkoutMinutes(store: $0) }
    let streak = await recomputedBackgroundStreak(
        store: store,
        storedDay: storedDay,
        storedMinutes: storedMinutes,
        todayMinutes: measured.minutes ?? storedMinutes,
        wake: wake
    )
    // Consume the edge, exactly like the crossing stamp above it: the next wake
    // must compare against what this one measured, not against what the last
    // one did.
    if let minutes = measured.minutes {
        BackgroundStreakRefresh.markMeasuredMinutes(minutes, at: now, defaults: defaults)
    }
    // Commit against the snapshot as it stands *now*, not the copy read before
    // the queries: several observers fire at once on a Garmin sync and the
    // recompute above can take seconds. A full read-modify-write from the
    // stale copy would put back the streak (and the counters) this pass read
    // at its own start, silently undoing whatever landed meanwhile.
    let current = SharedStore.read() ?? stored
    var snapshot = current.zeroedIfStale()
    // Connect IQ overlay (#189): the day's high-water floor, folded in with a
    // max — never a sum, and only onto the legs HealthKit answered. A leg it
    // refused keeps the stored value, so a Garmin total can't ride a read
    // nobody made. Calories stay HealthKit-only (Garmin's are a *total* burn).
    //
    // Each rewritten leg carries its own floor into the app group beside it
    // (#214): the widget process can't read `GarminSnapshotStore`, and without
    // the number its own live HealthKit read would have to be floored against
    // the stored *total* — which is what kept a legitimately falling counter
    // pinned at the day's high. Clamped to the counter it accompanies, so the
    // floor can never sit above the total it is holding up.
    //
    // Tied to the same `if let` on purpose. A refused leg keeps the stored
    // counter, so it must keep the stored floor too — that number may hold a
    // post-walk overlay (#158) this process knows nothing about, the pending walk
    // living in `TodayStore`'s memory. On a leg HealthKit *did* answer the walk
    // component goes, exactly as the counter itself does: `max(measured,
    // overlay)` has already dropped the walk lift from the total here, and a
    // floor left above it would be the inconsistency of the line above.
    let overlay = GarminSnapshotStore.readFloor(now: now, from: defaults)
    if let steps = measured.steps {
        // Santé answered: the counters are dated this wake.
        snapshot.writtenAt = now
        snapshot.steps = max(steps, overlay?.steps ?? 0)
        snapshot.floorSteps = min(overlay?.steps ?? 0, snapshot.steps)
    }
    if let minutes = measured.minutes {
        snapshot.minutes = ActiveMinutes.merged(minutes, with: overlay?.activeMinutes ?? 0)
        snapshot.floorMinutes = min(overlay?.activeMinutes ?? 0, snapshot.minutes)
    }
    if let distanceKm = measured.distanceKm {
        snapshot.distanceKm = max(distanceKm, overlay?.distanceKm ?? 0)
        snapshot.floorDistanceKm = min(overlay?.distanceKm ?? 0, snapshot.distanceKm)
    }
    if let calories = measured.calories { snapshot.calories = calories }
    if let waterML = measured.waterML { snapshot.waterML = waterML }
    if let streak { (snapshot.streak, snapshot.streakIsAtLeast) = (streak.days, streak.isAtLeast) }
    // The same figures read again reload nothing, and are still written for
    // their date.
    let changed = !snapshot.isUnchanged(from: current)
    if changed || snapshot.writtenAt != current.writtenAt { SharedStore.write(snapshot) }
    await EveningReminderSkip.run(minutes: snapshot.minutes, now: now, defaults: defaults)
    // The watch complication reads what the phone pushed (`WatchSyncStore`),
    // not the shared snapshot — without this it would keep a pre-repair streak
    // all day for a user who never opens the app (issue #194). Only on a real
    // recompute: quiet wakes would just add WatchConnectivity traffic.
    guard streak != nil else { return changed }
    broadcastStreak(of: snapshot, defaults: defaults)
    return changed
}

/// The recomputed streak, with the goals and preferences the watch shows
/// beside it, pushed to the watches.
nonisolated private func broadcastStreak(of snapshot: WidgetSnapshot, defaults: UserDefaults) {
    WatchSyncBroadcast.send(WatchSyncPayload(
        streak: snapshot.streak,
        minutesGoal: snapshot.minutesGoal,
        stepsGoal: snapshot.stepsGoal,
        hydrationEnabled: snapshot.hydrationEnabled,
        hydrationGoalML: snapshot.waterGoalML,
        hydrationGlassML: snapshot.hydrationGlassML,
        hydrationSnoozeMinutes: defaults.object(forKey: PreferenceKeys.hydrationSnoozeMinutes) as? Int ?? 15,
        // Read from the defaults rather than the snapshot: the widget snapshot
        // carries no activity mode (no widget shows one), and defaulting the
        // field here would push `.walking` over a running user's mode on every
        // Health wake — the watch would quietly go back to stamping walks
        // (issue #223).
        activityMode: BackgroundStreakRefresh.preferences(defaults: defaults).activityMode,
        favoriteSports: FavoriteSportsPreference.migratedFavoriteSports(in: defaults),
        // Same reason: a payload without it would hide the iPhone's last
        // sport from the watch until the app is opened (#743).
        lastSport: LastSportPreference.read(from: defaults),
        streakIsAtLeast: snapshot.streakIsAtLeast
    ))
}

/// Last dietaryWater total this observer saw, kept in the app's own defaults
/// — day-stamped so yesterday's total is never a baseline for today. The
/// shared snapshot can't serve as the "before" value: the widget's
/// `LogWaterIntent` rewrites it from its own process before (or racing) this
/// observer, which would mask exactly the glasses this path exists to catch.
nonisolated private let observedWaterTotalKey = "hydration.observedWaterML"
nonisolated private let observedWaterDayKey = "hydration.observedWaterAt"

/// A glass logged outside the app (widget intent, the Watch, another Health
/// app) never runs the in-app reschedule path, so a reminder could fire
/// minutes after it. This observer is the one hook that wakes for every water
/// sample; reshift today's grid when the total increased. It also fires for
/// the app's own writes, where the reschedule already ran — the second call
/// is harmless (the drink stamp lands seconds apart and the pending requests
/// are replaced deterministically). Decreases (sample deletions) and the
/// initial fire at observer registration must not shift anything.
nonisolated private func reshiftHydrationRemindersIfWaterIncreased(store: HKHealthStore) async {
    guard let total = await HealthKitTodaySums.sumIfAvailable(
        .dietaryWater, unit: .literUnit(with: .milli), store: store
    ) else { return }
    let defaults = UserDefaults.standard
    let previous = lastObservedWaterToday(defaults: defaults)
    defaults.set(total, forKey: observedWaterTotalKey)
    defaults.set(Date.now.timeIntervalSince1970, forKey: observedWaterDayKey)
    let enabled = defaults.bool(forKey: PreferenceKeys.hydrationEnabled)
        && defaults.bool(forKey: PreferenceKeys.hydrationRemindersEnabled)
    let lastDrinkStamp = defaults.double(forKey: HydrationReminderScheduler.lastDrinkKey)
    let lastDrinkAge: TimeInterval? = lastDrinkStamp > 0
        ? Date.now.timeIntervalSince1970 - lastDrinkStamp
        : nil
    guard HydrationReminderScheduler.shouldRescheduleAfterWaterDelivery(
        previousML: previous,
        currentML: Int(total),
        remindersEnabled: enabled,
        lastDrinkAge: lastDrinkAge
    ) else { return }
    await HydrationReminderScheduler().recordDrinkAndReschedule()
}

/// The total recorded by the last observation *today*, or nil when none —
/// so the day's first out-of-app glass counts as an increase from 0.
nonisolated private func lastObservedWaterToday(defaults: UserDefaults) -> Int? {
    let stamp = defaults.double(forKey: observedWaterDayKey)
    guard stamp > 0,
          Calendar.current.isDate(Date(timeIntervalSince1970: stamp), inSameDayAs: .now)
    else { return nil }
    return Int(defaults.double(forKey: observedWaterTotalKey))
}
