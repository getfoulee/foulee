import Foundation

/// iOS widget kind strings, shared between the app and the widget extension so
/// an AppIntent can reload a single widget by kind instead of burning every
/// widget's refresh budget (mirrors `WatchComplicationKind` on the watch side).
nonisolated public enum WidgetKind {
    public static let today = "com.eno33.foulee.todayWidget"
    public static let stat = "com.eno33.foulee.statWidget"
    public static let hydration = "com.eno33.foulee.hydrationWidget"
    public static let streak = "com.eno33.foulee.streakWidget"
    /// « Ta journée » (#1216): the rings, what is left, and « Démarrer ».
    public static let day = "com.eno33.foulee.dayWidget"

    /// Widgets showing today's counters — the only ones a Connect IQ snapshot
    /// can move (issue #189). The streak widget is deliberately absent: the
    /// overlay feeds the displayed counters, never the streak history.
    public static let counters = [today, stat, day]

    /// Widgets a recorded session can move (#787): the counters and the
    /// streak, not the water.
    public static let activity = counters + [streak]

    /// Every widget.
    public static let all = activity + [hydration]

    /// The widgets that draw what differs between `stored`, the snapshot in
    /// the app group, and `snapshot`, about to replace it (#787, #1585): the
    /// reload budget is spent on the widgets whose figures moved. One rule
    /// for the foreground and the background.
    ///
    /// By family, never by field of each widget: the counters and their
    /// goals, the streak, the water. Anything else that differs (the sport,
    /// hydration turned on, the forecast, the time slot) reloads them all,
    /// and so does a field added later. The dates say when, not what: they
    /// reload nothing (`WidgetSnapshot.isUnchanged`).
    public static func drawing(
        changesFrom stored: WidgetSnapshot?,
        to snapshot: WidgetSnapshot,
        today: Date = Calendar.current.startOfDay(for: .now)
    ) -> [String] {
        guard let stored, stored.day == today else { return all }
        guard !snapshot.isUnchanged(from: stored, today: today) else { return [] }
        var kinds: [String] = []
        if WidgetSnapshot.countersMoved(from: stored, to: snapshot) || stored.floors != snapshot.floors {
            kinds += counters
        }
        if stored.streak != snapshot.streak || stored.streakIsAtLeast != snapshot.streakIsAtLeast
            || stored.knownStreak(on: today) != snapshot.knownStreak(on: today) {
            // « Ta journée » draws the streak beside its rings.
            kinds += [streak, day]
        }
        if stored.isGoalMet != snapshot.isGoalMet || stored.pause != snapshot.pause {
            // The goal met takes « à sauver » off the streak (#758), and ends
            // a pause (#753).
            kinds.append(streak)
        }
        if stored.waterML != snapshot.waterML || stored.waterGoalML != snapshot.waterGoalML {
            kinds.append(hydration)
        }
        var rest = snapshot
        rest.takeFigures(of: stored)
        guard rest.isUnchanged(from: stored, today: today) else { return all }
        return all.filter(kinds.contains)
    }
}

nonisolated private extension WidgetSnapshot {
    /// What the app lifted over Santé, which a counter widget's own read may
    /// not drop below.
    var floors: [Double?] {
        [floorSteps.map(Double.init), floorMinutes.map(Double.init), floorDistanceKm]
    }

    /// The figures a family of widgets draws, taken from `other`: what still
    /// differs afterwards belongs to no family.
    mutating func takeFigures(of other: WidgetSnapshot) {
        (steps, stepsGoal, minutes, minutesGoal) = (other.steps, other.stepsGoal, other.minutes, other.minutesGoal)
        (distanceKm, calories) = (other.distanceKm, other.calories)
        (floorSteps, floorMinutes, floorDistanceKm) = (other.floorSteps, other.floorMinutes, other.floorDistanceKm)
        (streak, streakIsAtLeast, streakDay, pause) = (other.streak, other.streakIsAtLeast, other.streakDay, other.pause)
        (waterML, waterGoalML) = (other.waterML, other.waterGoalML)
    }
}
