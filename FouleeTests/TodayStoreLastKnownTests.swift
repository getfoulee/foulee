import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// « Aujourd'hui » at once (#910): the last known day at the first frame,
/// Santé's figures before the weather.
@Suite("Today at once")
struct TodayStoreLastKnownTests {
    private static let instant = Date(timeIntervalSince1970: 1_716_897_600) // 2024-05-28 12:00 UTC

    private func stored(day: Date) -> WidgetSnapshot {
        WidgetSnapshot(
            steps: 4_200, stepsGoal: 6_000, minutes: 25, minutesGoal: 20,
            distanceKm: 3.1, calories: 180, streak: 12, day: day
        )
    }

    /// The derivation with the store's default goals, at `instant`.
    private static let builder = TodaySnapshotBuilder(
        stepsGoal: DailyGoals.Defaults.steps,
        minutesGoal: DailyGoals.Defaults.minutes,
        activeDays: Weekday.workWeek,
        walkWindowStart: nil,
        now: instant
    )

    @Test("The last known day shows its figures, marked as still to refresh")
    func lastKnownToday() {
        let today = Calendar.current.startOfDay(for: Self.instant)

        let shown = Self.builder.lastKnown(stored(day: today))

        #expect(shown?.steps == 4_200)
        #expect(shown?.minutes == 25)
        #expect(shown?.streak == 12)
        #expect(shown?.hasWalkedToday == true)
        #expect(shown?.isLastKnown == true)
        #expect(Self.builder.lastKnown(nil) == nil)
    }

    @Test("A failed first read keeps the last known day's figures, never another day's")
    func lastKnownSurvivesAFailedRead() throws {
        let today = Calendar.current.startOfDay(for: Self.instant)
        let shown = try #require(Self.builder.lastKnown(stored(day: today)))

        let kept = Self.builder.keptCounters(shown)
        #expect(kept == HealthMetrics(steps: 4_200, distanceKm: 3.1, activeMinutes: 25, activeCalories: 180))

        var tomorrow = Self.builder
        tomorrow.now = Self.instant.addingTimeInterval(86_400)
        #expect(tomorrow.keptCounters(shown) == nil)
        #expect(Self.builder.keptCounters(nil) == nil)
    }

    @Test("Yesterday's figures read as zeros, the streak stands")
    func lastKnownYesterday() throws {
        let yesterday = Calendar.current.startOfDay(for: Self.instant.addingTimeInterval(-86_400))

        let shown = try #require(Self.builder.lastKnown(stored(day: yesterday)))

        #expect(shown.steps == 0)
        #expect(shown.minutes == 0)
        #expect(shown.streak == 12)
    }

    @Test("The first launch's outline is an empty day with the user's goals")
    func outline() {
        let shown = Self.builder.outline

        #expect(shown.steps == 0)
        #expect(shown.minutes == 0)
        #expect(shown.streak == 0)
        #expect(shown.stepsGoal == DailyGoals.Defaults.steps)
        #expect(!shown.weather.isAvailable)
        #expect(shown.isLastKnown)
    }

    @Test("Santé's figures are on screen before the weather has answered")
    func figuresBeforeWeather() async throws {
        let (gate, release) = AsyncStream<Void>.makeStream()
        try await withDependencies {
            $0.date = .constant(Self.instant)
            $0.healthMetrics = .previewValue
            $0.location = .previewValue
            $0.weather = WeatherClient(forecast: { _, _ in
                for await _ in gate { break }
                return WeatherSnapshot(temperatureCelsius: 18, condition: "Ensoleillé", advice: "idéal")
            })
        } operation: {
            let store = TodayStore()
            let refresh = Task { await store.refresh() }
            await waitUntil { store.snapshot != nil }

            let first = try #require(store.snapshot)
            #expect(!first.weather.isAvailable)

            release.yield()
            release.finish()
            await refresh.value
            #expect(store.snapshot?.weather.temperatureCelsius == 18)
        }
    }
}
