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
}
