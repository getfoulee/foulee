import FouleeDomain
import Foundation

extension DailyGoals {
    /// The home's rings for `snapshot` (`TodayHeroCard`).
    init(_ snapshot: TodaySnapshot) {
        self.init(
            steps: snapshot.steps,
            stepsGoal: snapshot.stepsGoal,
            minutes: snapshot.minutes,
            minutesGoal: snapshot.minutesGoal,
            hasWalkedToday: snapshot.hasWalkedToday
        )
    }
}
