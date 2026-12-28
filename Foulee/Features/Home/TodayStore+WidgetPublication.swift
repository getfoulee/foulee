import FouleeDomain
import Foundation

/// The store's side of `TodayWidgetPublication`: the inputs it gathers, and
/// when it publishes.
extension TodayStore {
    /// Mirror the current snapshot into the shared app group, refresh the
    /// widgets and push the streak to the watches. Cheap; safe to call on
    /// every refresh / goal change.
    func publishToWidgets() {
        let stored = SharedStore.read()
        widgetPublication(stored: stored)?.publish(over: stored)
    }

    /// Sends the watches the payload alone, the widgets untouched: a sport
    /// picked on the iPhone must reach the wrist's « Démarrer » now (#1120),
    /// and the widgets show nothing of it, so their reload budget is spared.
    func publishToWatch() {
        widgetPublication(stored: SharedStore.read())?.sendToWatch()
    }

    /// The current snapshot projected onto `stored` — the app group as it
    /// stands right now; nil before the first snapshot. Internal so the
    /// per-leg rules are testable without racing on the app group.
    func widgetPublication(stored: WidgetSnapshot?) -> TodayWidgetPublication? {
        guard let snapshot else { return nil }
        let pass = TodayWidgetPublication.Pass(
            isMetricsKnown: isMetricsKnown,
            isHistoryKnown: isHistoryKnown,
            watchFloor: garmin.today,
            walkFloor: walk.floor,
            // The store's own clock, as everywhere else in this pass (#1075).
            day: Calendar.current.startOfDay(for: date.now),
            now: date.now
        )
        let payload = WatchSyncPayload(
            streak: snapshot.streak,
            minutesGoal: inputs.minutesGoal,
            stepsGoal: inputs.stepsGoal,
            hydrationEnabled: inputs.hydrationEnabled,
            hydrationGoalML: inputs.hydrationGoalML,
            hydrationGlassML: inputs.hydrationGlassML,
            hydrationSnoozeMinutes: inputs.hydrationSnoozeMinutes,
            activityMode: activityMode,
            favoriteSports: inputs.favoriteSports,
            lastSport: inputs.lastSport,
            streakIsAtLeast: snapshot.streakLimit.isAtLeast,
            activeDays: inputs.activeDays,
            pause: snapshot.pause
        )
        return TodayWidgetPublication(snapshot, payload: payload, startActivity: startActivity, pass: pass, stored: stored)
    }
}
