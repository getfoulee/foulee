import FouleeDomain
import Foundation

extension TodayStore {
    /// What `historyStart` does to the streak drawn from `history` (#1055).
    func streakLimit(history: [DailyMinutes], today: Date) -> StreakLimit {
        guard historyStart != nil else { return .none }
        let reaches = StreakCalculator.reachesHistoryStart(
            history: history,
            goalMinutes: minutesGoal,
            activeDays: activeDays,
            today: today,
            readsFrom: historyStart
        )
        return reaches ? .streakAndRecord : .recordOnly
    }
}
