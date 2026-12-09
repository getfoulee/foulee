import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The Bilan opening on what the home card already read (#914).
@Suite("Recap store seed")
struct RecapStoreSeedTests {
    private let calendar = Calendar.iso8601Monday

    private var saturday: Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 12))!
    }

    /// #914: the Bilan opens on what the home card already read.
    @Test("A store that has read nothing opens on another's read, and only then")
    func seedFromHome() async {
        let minutes = LockedRef(30)
        let today = calendar.startOfDay(for: saturday)
        await withDependencies {
            $0.date = .constant(saturday)
            $0.healthKit = HealthKitClient(
                requestAuthorization: { true },
                todayMetrics: { .zero },
                saveWorkout: { _ in },
                dailyMinutes: { _ in [DailyMinutes(date: today, minutes: minutes.value)] },
                recentWorkouts: { _ in [] },
                workoutDetail: { WorkoutDetail(summary: $0, heartRateSamples: [], stepsCount: 0) },
                metricSeries: { _, _ in [] }
            )
        } operation: {
            let home = RecapStore()
            await home.load(goalMinutes: 20, activeDays: Set(Weekday.allCases))
            let bilan = RecapStore()

            bilan.seed(from: home)
            #expect(bilan.recaps[.week]?.totals.minutes == 30)
            let week = RecapPeriod.current(.week, at: saturday, calendar: calendar)
            #expect(bilan.content(for: week)?.recap.totals.minutes == 30)

            // Its own read is never overwritten by an older one.
            minutes.set(45)
            await bilan.load(goalMinutes: 20, activeDays: Set(Weekday.allCases))
            bilan.seed(from: home)
            #expect(bilan.recaps[.week]?.totals.minutes == 45)
        }
    }
}
