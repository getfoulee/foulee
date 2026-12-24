import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The forecast is for the outing window, not for noon (issue #327).
///
/// It moved from its own « Météo · 12 h » card onto the hero, next to « Départ
/// dans 3 h » — where a noon reading for an 18:30 window would read as the
/// weather the user is about to go out in, and be wrong.
@Suite("Today weather follows the window")
struct TodayStoreWeatherTimeTests {
    /// Every hour the store asked the forecast for, in order.
    nonisolated private final class AskedTimes: @unchecked Sendable {
        private let lock = NSLock()
        private var values: [Date] = []
        func append(_ date: Date) { lock.withLock { values.append(date) } }
        var all: [Date] { lock.withLock { values } }
    }

    private static let instant = Date(timeIntervalSince1970: 1_716_897_600) // 2024-05-28 12:00 UTC

    private func hourAndMinute(_ date: Date) -> [Int] {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return [parts.hour ?? -1, parts.minute ?? -1]
    }

    @Test("Refresh asks for the window's start today, then again when the window moves")
    func forecastFollowsTheWindow() async throws {
        let asked = AskedTimes()
        let suiteName = "TodayStoreWeatherTimeTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let preferences = UserPreferences(defaults: defaults)

        try await withDependencies {
            $0.date = .constant(Self.instant)
            $0.healthMetrics = .previewValue
            $0.location = .previewValue
            $0.weather = WeatherClient(forecast: { _, time in
                asked.append(time)
                return WeatherSnapshot(temperatureCelsius: 18, condition: "Ensoleillé", advice: "idéal")
            })
        } operation: {
            let store = TodayStore()
            preferences.timeSlotEnabled = true
            preferences.walkWindowStart = TimeOfDay(hour: 12, minute: 30)
            store.apply(preferences: preferences)
            await store.refresh()
            await store.weatherRead?.value

            let first = try #require(asked.all.last)
            #expect(hourAndMinute(first) == [12, 30])
            #expect(Calendar.current.isDate(first, inSameDayAs: Self.instant))

            preferences.walkWindowStart = TimeOfDay(hour: 18, minute: 30)
            store.apply(preferences: preferences)
            await waitUntil { hourAndMinute(asked.all.last ?? first) == [18, 30] }
            #expect(hourAndMinute(try #require(asked.all.last)) == [18, 30])
        }
    }

    /// #931: without a time slot, the weather is the current one.
    @Test("Without a time slot, refresh asks for the weather now")
    func forecastIsNowWithoutSlot() async throws {
        let asked = AskedTimes()
        let suiteName = "TodayStoreWeatherTimeTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let preferences = UserPreferences(defaults: defaults)
        preferences.timeSlotEnabled = false

        try await withDependencies {
            $0.date = .constant(Self.instant)
            $0.healthMetrics = .previewValue
            $0.location = .previewValue
            $0.weather = WeatherClient(forecast: { _, time in
                asked.append(time)
                return WeatherSnapshot(temperatureCelsius: 18, condition: "Ensoleillé", advice: "idéal")
            })
        } operation: {
            let store = TodayStore()
            store.apply(preferences: preferences)
            await store.refresh()
            await store.weatherRead?.value

            let time = try #require(asked.all.last)
            #expect(time == Self.instant)
            #expect(store.snapshot?.walkWindowStart == nil)
        }
    }
}
