/// The goals a new install starts with, and what every reader falls back to
/// when a value is missing (#790): the iPhone's settings, the widgets, the
/// watch, the background refresh. Named once here rather than written at each.
nonisolated public extension DailyGoals {
    enum Defaults {
        public static let steps = 6_000
        public static let minutes = 20
        public static let waterML = 2_000
        public static let glassML = 250
    }
}
