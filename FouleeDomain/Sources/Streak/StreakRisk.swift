import Foundation

/// When a streak is in danger (#758): on the evening of a day the user moves
/// on, while the day's goal is not met. The Série widget and the watch's
/// complication then say « à sauver », and rise in the Smart Stack.
nonisolated public enum StreakRisk {
    /// The hour the evening starts at: late enough to be worth a word, early
    /// enough to still go out.
    public static let eveningHour = 18

    /// From when on `now`'s day the streak is in danger, or `nil` when it is
    /// not: no streak, the goal met, a rest day, a pause (#753), or active days
    /// nobody sent.
    public static func start(
        streak: Int,
        isGoalMet: Bool,
        activeDays: Set<Weekday>?,
        pause: StreakPause? = nil,
        now: Date,
        calendar: Calendar = .current
    ) -> Date? {
        guard streak > 0, !isGoalMet, let activeDays, pause?.covers(now, calendar: calendar) != true,
              StreakCalculator.isActive(now, activeDays: activeDays, calendar: calendar) else { return nil }
        return calendar.date(bySettingHour: eveningHour, minute: 0, second: 0, of: now)
    }
}

nonisolated public extension StreakEntry {
    /// This entry, then what it becomes tonight if the streak is in danger
    /// from `start`: drawn ahead, so the evening costs no reload. At midnight
    /// « ce soir » is over, whenever the system reloads.
    func entries(inDangerFrom start: Date?, calendar: Calendar = .current) -> [StreakEntry] {
        guard let start else { return [self] }
        let midnight = calendar.startOfDay(1, daysFrom: date)
        let evening = StreakEntry(copying: self, date: max(date, start), isAtRisk: true)
        let night = StreakEntry(copying: self, date: midnight, isAtRisk: false)
        return date < start ? [self, evening, night] : [evening, night]
    }

    /// How much the entry asks to rise in the Smart Stack.
    var relevanceScore: Float { isAtRisk ? 1 : 0.2 }

    private init(copying entry: StreakEntry, date: Date, isAtRisk: Bool) {
        self.init(
            date: date,
            streak: entry.streak,
            activityMode: entry.activityMode,
            isAtLeast: entry.isAtLeast,
            isKnown: entry.isKnown,
            isAtRisk: isAtRisk,
            isPaused: entry.isPaused
        )
    }
}
