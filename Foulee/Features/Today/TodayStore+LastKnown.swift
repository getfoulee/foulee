import FouleeDomain
import Foundation

extension TodayStore {
    /// No forecast: no location, WeatherKit down, or none read yet.
    static var unavailableWeather: WeatherSnapshot {
        WeatherSnapshot(temperatureCelsius: 0, condition: "—", advice: "")
    }

    /// The day as the widgets were last given it (#910), so a cold launch
    /// shows figures at its first frame instead of « Connexion à Santé… »
    /// while Santé, the GPS and WeatherKit answer. Yesterday's figures read as
    /// zeros, as in the widgets; the streak stands. `nil` on the very first
    /// launch, which has nothing to show yet.
    func lastKnownSnapshot(_ stored: WidgetSnapshot?, now: Date) -> TodaySnapshot? {
        guard let stored else { return nil }
        let day = stored.zeroedIfStale(today: Calendar.current.startOfDay(for: now))
        return TodaySnapshot(
            date: now,
            steps: day.steps,
            stepsGoal: stepsGoal,
            minutes: day.minutes,
            minutesGoal: minutesGoal,
            distanceKm: day.distanceKm,
            calories: day.calories,
            streak: day.streak,
            bestStreak: day.streak,
            weather: Self.unavailableWeather,
            weekMinutes: [],
            walkWindowStart: walkWindowStart,
            hasWalkedToday: day.minutes >= minutesGoal,
            isRestDay: false,
            isLastKnown: true
        )
    }
}
