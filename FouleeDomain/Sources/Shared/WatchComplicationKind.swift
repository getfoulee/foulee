import Foundation

/// Watch complication kind strings, shared between the watch app and its
/// widget extension so the app can reload a single complication by kind.
nonisolated public enum WatchComplicationKind {
    public static let hydration = "com.eno33.foulee.watchHydrationComplication"
    /// « Démarrer » on the watch face (#1050).
    public static let start = "com.eno33.foulee.watchStartComplication"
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
