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

    @Test("The last known day shows its figures, marked as still to refresh")
    func lastKnownToday() throws {
        withDependencies {
            $0.date = .constant(Self.instant)
        } operation: {
            let store = TodayStore()
            let today = Calendar.current.startOfDay(for: Self.instant)

            let shown = store.lastKnownSnapshot(stored(day: today), now: Self.instant)

            #expect(shown?.steps == 4_200)
            #expect(shown?.minutes == 25)
            #expect(shown?.streak == 12)
            #expect(shown?.hasWalkedToday == true)
            #expect(shown?.isLastKnown == true)
            #expect(store.lastKnownSnapshot(nil, now: Self.instant) == nil)
        }
    }

    @Test("Yesterday's figures read as zeros, the streak stands")
    func lastKnownYesterday() throws {
        let store = withDependencies { $0.date = .constant(Self.instant) } operation: { TodayStore() }
        let yesterday = Calendar.current.startOfDay(for: Self.instant.addingTimeInterval(-86_400))

        let shown = try #require(store.lastKnownSnapshot(stored(day: yesterday), now: Self.instant))

        #expect(shown.steps == 0)
        #expect(shown.minutes == 0)
        #expect(shown.streak == 12)
    }

    @Test("Santé's figures are on screen before the weather has answered")
    func figuresBeforeWeather() async throws {
        let (gate, release) = AsyncStream<Void>.makeStream()
        try await withDependencies {
            $0.date = .constant(Self.instant)
            $0.healthKit = .previewValue
            $0.location = .previewValue
            $0.weather = WeatherClient(forecast: { _, _ in
                for await _ in gate { break }
                return WeatherSnapshot(temperatureCelsius: 18, condition: "Ensoleillé", advice: "idéal")
            })
        } operation: {
            let store = TodayStore()
            let refresh = Task { await store.refresh() }
            for _ in 0..<500 where store.snapshot == nil {
                try await Task.sleep(for: .milliseconds(10))
            }

            let first = try #require(store.snapshot)
            #expect(!first.weather.isAvailable)

            release.yield()
            release.finish()
            await refresh.value
            #expect(store.snapshot?.weather.temperatureCelsius == 18)
        }
    }
}
