import Dependencies
import FouleeDomain
import FouleeHealth
import Foundation
@preconcurrency import HealthKit

/// What a pass reads from Santé, as closures: the reads of each kind of wake
/// are counted in a test without Santé (#1585).
nonisolated struct HealthWakeReads: Sendable {
    /// Today's counters among those named: one query each, two for the
    /// minutes (exercise time and today's workouts). The others are nil.
    var counters: @Sendable (Set<DayCounter>) async -> HealthKitTodaySums.Counters
    /// The days the streak is counted from: two queries over
    /// `StreakCalculator.historyWindowDays`. `nil` when Santé refused, or
    /// took longer than `BackgroundStreakRefresh.recomputeDeadline`.
    var streakHistory: @Sendable () async -> [DailyMinutes]?
    /// The first day Santé shares (#1055): one query, on iOS 27.
    var historyStart: @Sendable () async -> Date?

    static func live(store: HKHealthStore) -> HealthWakeReads {
        HealthWakeReads(
            counters: { wanted in
                guard !wanted.isEmpty else { return HealthKitTodaySums.Counters() }
                // The app's own workout minutes: they add the Garmin outings
                // Santé doesn't have yet (ADR 0009), which the other
                // processes can't read.
                return await HealthKitTodaySums.counters(store: store, only: wanted) {
                    try await todayWorkoutMinutes(store: $0)
                }
            },
            // A HealthKit continuation can't be interrupted: the query the
            // deadline abandoned finishes unobserved and the next wake
            // retries.
            streakHistory: {
                try? await Deadline.run({
                    try await mergedDailyMinutes(
                        store: store,
                        minutesType: MetricID.minutes.quantityType,
                        daysBack: StreakCalculator.historyWindowDays
                    )
                }, expiringAfter: Deadline.after(.seconds(BackgroundStreakRefresh.recomputeDeadline)))
            },
            historyStart: {
                await limitedHistoryStart(
                    store: store,
                    types: [MetricID.minutes.quantityType, HKWorkoutType.workoutType()]
                )
            }
        )
    }
}

/// One pass over the wakes that arrived together (#1585): the counters they
/// can have moved are read once and laid over the widgets' snapshot, the
/// widgets that draw what changed are reloaded, then each kind adds its own:
/// the reminders shifted after a glass, the outing announced (#529).
///
/// Every wake used to run this on its own, six queries each, three at once
/// on a Garmin sync. `MergedPasses` runs one at a time and cancels the one
/// that outlives its deadline: nothing is written past a cancellation.
nonisolated struct HealthWakePass {
    var reads: HealthWakeReads
    var defaults: UserDefaults = .standard
    var isForeground: @Sendable () -> Bool = { ForegroundPresence.isActive }
    var readSnapshot: @Sendable () -> WidgetSnapshot? = { SharedStore.read() }
    var writeSnapshot: @Sendable (WidgetSnapshot) -> Void = { SharedStore.write($0) }
    var reload: @Sendable ([String]) -> Void = { reloadWidgets(ofKinds: $0) }
    var broadcast: @Sendable (WidgetSnapshot, UserDefaults) -> Void = { broadcastStreak(of: $0, defaults: $1) }

    @Dependency(\.date) var date

    func run(_ kinds: HealthWake) async {
        let now = date.now
        // In the foreground the home reads the day and publishes it (#1477):
        // the observers then leave the snapshot alone.
        let refreshing = kinds.refreshingSnapshot(inForeground: isForeground())
        let measured = await refreshSnapshot(for: refreshing, readingWater: kinds.contains(.water), now: now)
        guard !Task.isCancelled else { return }
        if kinds.contains(.water) {
            await reshiftHydrationReminders(waterML: measured.waterML, now: now)
        }
        guard !Task.isCancelled else { return }
        // An outing that just landed in Santé: announce it (#529).
        if kinds.contains(.workouts) {
            await SessionNotifier().outingsChanged(now: now, defaults: defaults)
        }
    }

    /// Overlay today's live sums onto the stored widget snapshot, and return
    /// what was read. Skips the snapshot when there is none yet (first launch
    /// publishes one); a read Santé refused (locked phone) keeps the last
    /// known value. The streak rides along only when these wakes can have
    /// changed it (`BackgroundStreakRefresh`). An identical snapshot reloads
    /// nothing (#1477, ADR 0031 D6).
    private func refreshSnapshot(
        for wakes: HealthWake,
        readingWater: Bool,
        now: Date
    ) async -> HealthKitTodaySums.Counters {
        guard !wakes.isEmpty, let stored = readSnapshot() else {
            // Nothing to publish: the water alone, for the reminders.
            return await reads.counters(readingWater ? [.water] : [])
        }
        // The goal crossing is judged on a HealthKit-only scale of its own (#189).
        // The shared snapshot's minutes now carry the Connect IQ overlay, so using
        // them here would let a watch total pre-consume the crossing edge, or fire
        // it on minutes HealthKit never measured, for a streak whose history is
        // HealthKit's alone. `nil` (no measurement today: first wake after an
        // install or an update) reads as 0, which at worst buys one extra recompute
        // on the day's first wake.
        let storedMinutes = BackgroundStreakRefresh.lastMeasuredMinutesToday(defaults: defaults, now: now) ?? 0
        let measured = await reads.counters(wakes.counters.union(readingWater ? [.water] : []))
        // A pass given up on writes nothing, here or below: the next one
        // reads again.
        guard !Task.isCancelled else { return measured }
        // A wake that did not read the minutes still rolls the day over and
        // retries a crossing no recompute confirmed.
        let streak = await recomputedBackgroundStreak(
            reads: reads,
            measure: BackgroundStreakMeasure(
                storedDay: stored.day,
                storedMinutes: storedMinutes,
                todayMinutes: measured.minutes ?? storedMinutes,
                // A workout delivery is the one wake that can have repaired
                // a past day for a Garmin user.
                wake: wakes.contains(.workouts) ? .workout : .other
            ),
            now: now,
            defaults: defaults
        )
        // Consume the edge, exactly like the crossing stamp above it: the next wake
        // must compare against what this one measured, not against what the last
        // one did.
        if let minutes = measured.minutes {
            BackgroundStreakRefresh.markMeasuredMinutes(minutes, at: now, defaults: defaults)
        }
        guard !Task.isCancelled else { return measured }
        // Commit against the snapshot as it stands *now*, not the copy read before
        // the queries: the home or a widget's intent can have written meanwhile,
        // and the recompute above can take seconds. A full read-modify-write from
        // the stale copy would put back the streak (and the counters) this pass
        // read at its own start, silently undoing whatever landed meanwhile.
        let current = readSnapshot() ?? stored
        let today = Calendar.current.startOfDay(for: now)
        var snapshot = current.zeroedIfStale(today: today)
        overlay(measured, onto: &snapshot, now: now)
        if let streak {
            (snapshot.streak, snapshot.streakIsAtLeast) = (streak.days, streak.isAtLeast)
            snapshot.streakDay = today
            snapshot.pause = streak.pause
        }
        // The same figures read again reload nothing, and are still written for
        // their dates.
        let changed = WidgetKind.drawing(changesFrom: current, to: snapshot, today: today)
        let isDatedAnew = snapshot.writtenAt != current.writtenAt || snapshot.streakDay != current.streakDay
        if !changed.isEmpty || isDatedAnew { writeSnapshot(snapshot) }
        if wakes == .garmin {
            // The watch pushes every five minutes: its reloads are rationed.
            let moved = WidgetSnapshot.countersMoved(from: current, to: snapshot)
            reload(GarminSnapshotIngestion.kindsToReload(countersMoved: moved, now: now, defaults: defaults))
        } else {
            reload(changed)
        }
        await EveningReminderSkip.run(minutes: snapshot.minutes, now: now, defaults: defaults)
        // The watch complication reads what the phone pushed (`WatchSyncStore`),
        // not the shared snapshot: without this it would keep a pre-repair streak
        // all day for a user who never opens the app (issue #194). Only on a real
        // recompute: quiet wakes would just add WatchConnectivity traffic.
        if streak != nil { broadcast(snapshot, defaults) }
        return measured
    }

    /// Connect IQ overlay (#189): the day's high-water floor, folded in with a
    /// max, never a sum, and only onto the legs HealthKit answered. A leg it
    /// refused, or that this pass did not read, keeps the stored value, so a
    /// Garmin total can't ride a read nobody made. Calories stay HealthKit-only
    /// (Garmin's are a *total* burn).
    ///
    /// Each rewritten leg carries its own floor into the app group beside it
    /// (#214): the widget process can't read `GarminSnapshotStore`, and without
    /// the number its own live HealthKit read would have to be floored against
    /// the stored *total*, which is what kept a legitimately falling counter
    /// pinned at the day's high. Clamped to the counter it accompanies, so the
    /// floor can never sit above the total it is holding up.
    ///
    /// Tied to the same `if let` on purpose. A refused leg keeps the stored
    /// counter, so it must keep the stored floor too: that number may hold a
    /// post-walk overlay (#158) this process knows nothing about, the pending walk
    /// living in `TodayStore`'s memory. On a leg HealthKit *did* answer the walk
    /// component goes, exactly as the counter itself does: `max(measured,
    /// overlay)` has already dropped the walk lift from the total here, and a
    /// floor left above it would be the inconsistency of the line above.
    private func overlay(_ measured: HealthKitTodaySums.Counters, onto snapshot: inout WidgetSnapshot, now: Date) {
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
    }

    /// A glass logged outside the app (widget intent, the Watch, another Health
    /// app) never runs the in-app reschedule path, so a reminder could fire
    /// minutes after it. The water observer is the one hook that wakes for every
    /// water sample; reshift today's grid when the total increased. It also fires
    /// for the app's own writes, where the reschedule already ran: those are
    /// left alone (`ownWriteDebounce`). Decreases (sample deletions) and the
    /// initial fire at observer registration must not shift anything.
    private func reshiftHydrationReminders(waterML total: Int?, now: Date) async {
        guard let total else { return }
        let previous = ObservedWater.totalToday(defaults: defaults, now: now)
        ObservedWater.keep(total, at: now, defaults: defaults)
        let preferences = PreferencesSnapshot(defaults: defaults)
        let enabled = preferences.hydrationEnabled && preferences.hydrationRemindersEnabled
        let lastDrinkStamp = defaults.double(forKey: HydrationReminderScheduler.lastDrinkKey)
        let lastDrinkAge: TimeInterval? = lastDrinkStamp > 0
            ? now.timeIntervalSince1970 - lastDrinkStamp
            : nil
        guard HydrationReminderScheduler.shouldRescheduleAfterWaterDelivery(
            previousML: previous,
            currentML: total,
            remindersEnabled: enabled,
            lastDrinkAge: lastDrinkAge
        ) else { return }
        await HydrationReminderScheduler().recordDrinkAndReschedule(defaults: defaults, now: now)
    }
}

/// Last dietaryWater total the water observer saw, kept in the app's own
/// defaults, day-stamped so yesterday's total is never a baseline for today.
/// The shared snapshot can't serve as the "before" value: the widget's
/// `LogWaterIntent` rewrites it from its own process before (or racing) the
/// observer, which would mask exactly the glasses this path exists to catch.
nonisolated private enum ObservedWater {
    private static let totalKey = "hydration.observedWaterML"
    private static let dayKey = "hydration.observedWaterAt"

    /// The total recorded by the last observation *today*, or nil when none,
    /// so the day's first out-of-app glass counts as an increase from 0.
    static func totalToday(defaults: UserDefaults, now: Date) -> Int? {
        let stamp = defaults.double(forKey: dayKey)
        guard stamp > 0,
              Calendar.current.isDate(Date(timeIntervalSince1970: stamp), inSameDayAs: now)
        else { return nil }
        return Int(defaults.double(forKey: totalKey))
    }

    static func keep(_ total: Int, at now: Date, defaults: UserDefaults) {
        defaults.set(Double(total), forKey: totalKey)
        defaults.set(now.timeIntervalSince1970, forKey: dayKey)
    }
}

/// The recomputed streak, with the goals and preferences the watch shows
/// beside it, pushed to the watches.
nonisolated private func broadcastStreak(of snapshot: WidgetSnapshot, defaults: UserDefaults) {
    let preferences = PreferencesSnapshot(defaults: defaults)
    WatchSyncBroadcast.send(WatchSyncPayload(
        streak: snapshot.streak,
        minutesGoal: snapshot.minutesGoal,
        stepsGoal: snapshot.stepsGoal,
        hydrationEnabled: snapshot.hydrationEnabled,
        hydrationGoalML: snapshot.waterGoalML,
        hydrationGlassML: snapshot.hydrationGlassML,
        hydrationSnoozeMinutes: preferences.hydrationSnoozeMinutes,
        // Read from the preferences rather than the snapshot: the widget
        // snapshot carries no activity mode (no widget shows one), and
        // defaulting the field here would push `.walking` over a running
        // user's mode on every Health wake: the watch would quietly go back
        // to stamping walks (issue #223).
        activityMode: preferences.activityMode,
        favoriteSports: preferences.favoriteSports,
        // Same reason: a payload without it would hide the iPhone's last
        // sport from the watch until the app is opened (#743).
        lastSport: LastSportPreference.read(from: defaults),
        streakIsAtLeast: snapshot.streakIsAtLeast,
        activeDays: preferences.activeDays,
        pause: snapshot.pause,
        // The day this pass counted the streak on; `day` is only stamped by
        // the write.
        goalMetOn: snapshot.isGoalMet ? snapshot.streakDay : nil
    ))
}
