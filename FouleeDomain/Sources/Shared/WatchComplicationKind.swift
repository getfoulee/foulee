import Foundation

/// Watch complication kind strings, shared between the watch app and its
/// widget extension so the app can reload a single complication by kind.
nonisolated public enum WatchComplicationKind {
    public static let hydration = "com.eno33.foulee.watchHydrationComplication"
    /// « Démarrer » on the watch face (#1050).
    public static let start = "com.eno33.foulee.watchStartComplication"
    /// « Série »: the streak the iPhone synced.
    public static let streak = "com.eno33.foulee.streakComplication"
    /// « Statistique »: one figure of the day, read from Santé.
    public static let stat = "com.eno33.foulee.watchStatComplication"

    /// The complications a payload from the iPhone changes, each by the
    /// fields it draws: a setting none of them reads reloads none, and a
    /// first payload reloads them all.
    public static func kinds(changedFrom old: WatchSyncPayload?, to new: WatchSyncPayload) -> [String] {
        guard let old else { return [streak, stat, hydration, start] }
        var kinds: [String] = []
        if old.streak != new.streak || old.streakIsAtLeast != new.streakIsAtLeast
            || old.activeDays != new.activeDays || old.pause != new.pause
            || old.goalMetOn != new.goalMetOn || old.minutesGoal != new.minutesGoal {
            kinds.append(streak)
        }
        if old.stepsGoal != new.stepsGoal || old.minutesGoal != new.minutesGoal { kinds.append(stat) }
        if old.hydrationGoalML != new.hydrationGoalML { kinds.append(hydration) }
        if old.lastSport != new.lastSport || old.favorites != new.favorites { kinds.append(start) }
        return kinds
    }
}

/// The link the watch face's « Démarrer » opens (#1050): the app starts the
/// sport « Démarrer » would. Nothing else rides it, so no other link can
/// start a session.
nonisolated public enum WatchStartLink {
    public static let url = URL(string: "foulee://start")!

    public static func isStart(_ url: URL) -> Bool {
        url == Self.url
    }
}
