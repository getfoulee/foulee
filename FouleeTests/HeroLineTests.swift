import Foundation
@testable import Foulee
import Testing

/// The home never shows a full ring beside a message that ignores it (#1083).
struct HeroLineTests {
    private func snapshot(steps: Int, minutes: Int, walked: Bool = false, restDay: Bool = false) -> TodaySnapshot {
        TodaySnapshot(
            date: Date(timeIntervalSince1970: 0),
            steps: steps,
            stepsGoal: 7_500,
            minutes: minutes,
            minutesGoal: 30,
            distanceKm: 0,
            calories: 0,
            streak: 0,
            bestStreak: 0,
            weather: WeatherSnapshot(temperatureCelsius: 0, condition: "", advice: ""),
            weekMinutes: [],
            walkWindowStart: nil,
            hasWalkedToday: walked,
            isRestDay: restDay
        )
    }

    @Test("Steps met with minutes left says what the streak still needs")
    func stepsMetMinutesLeft() {
        #expect(snapshot(steps: 9_530, minutes: 0).stepsMetMinutesLeft)
        #expect(!snapshot(steps: 6_000, minutes: 0).stepsMetMinutesLeft)
        #expect(!snapshot(steps: 9_530, minutes: 30, walked: true).stepsMetMinutesLeft)
    }

    @Test("A rest day with a full steps ring or some activity is greeted, an idle one is not")
    func movedOnRestDay() {
        #expect(snapshot(steps: 9_530, minutes: 0, restDay: true).movedOnRestDay)
        #expect(snapshot(steps: 1_000, minutes: 12, restDay: true).movedOnRestDay)
        #expect(!snapshot(steps: 1_000, minutes: 0, restDay: true).movedOnRestDay)
        #expect(!snapshot(steps: 9_530, minutes: 0).movedOnRestDay)
    }
}
