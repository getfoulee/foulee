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

    /// Local noon: the slots below are ahead of it or behind it wherever
    /// the suite runs.
    private static let instant = referenceNoon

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
            let store = TodayStore(recap: RecapStore())
            preferences.timeSlotEnabled = true
            preferences.walkWindowStart = TimeOfDay(hour: 12, minute: 30)
            store.apply(preferences: preferences)
            await store.refresh()
            await store.weatherRead?.value

            let first = try #require(asked.all.last)
            #expect(hourAndMinute(first) == [12, 30])
            #expect(Calendar.current.isDate(first, inSameDayAs: Self.instant))
            #expect(store.snapshot?.weather.slotStart == DateComponents(hour: 12, minute: 30))

            preferences.walkWindowStart = TimeOfDay(hour: 18, minute: 30)
            store.apply(preferences: preferences)
            await waitUntil { hourAndMinute(asked.all.last ?? first) == [18, 30] }
            #expect(hourAndMinute(try #require(asked.all.last)) == [18, 30])
        }
    }

    /// #1586: at 20:00 with a slot at 12:00, the header showed the weather
    /// of 20:00 under « Météo à 12:00 ».
    @Test("Once the slot has begun, refresh asks for the weather now and no longer names the slot")
    func forecastIsNowOnceTheSlotHasBegun() async throws {
        let asked = AskedTimes()
        let suiteName = "TodayStoreWeatherTimeTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let preferences = UserPreferences(defaults: defaults)
        preferences.timeSlotEnabled = true
        preferences.walkWindowStart = TimeOfDay(hour: 12, minute: 0)
        preferences.walkWindowEnd = TimeOfDay(hour: 13, minute: 0)

        try await withDependencies {
            $0.date = .constant(Self.instant)
            $0.healthMetrics = .previewValue
            $0.location = .previewValue
            $0.weather = WeatherClient(forecast: { _, time in
                asked.append(time)
                return WeatherSnapshot(temperatureCelsius: 18, condition: "Ensoleillé", advice: "idéal")
            })
        } operation: {
            let store = TodayStore(recap: RecapStore())
            store.apply(preferences: preferences)
            await store.refresh()
            await store.weatherRead?.value

            #expect(try #require(asked.all.last) == Self.instant)
            let snapshot = try #require(store.snapshot)
            #expect(snapshot.weather.isAvailable)
            #expect(snapshot.weather.slotStart == nil)
            #expect(snapshot.slotMoment(at: Self.instant) == .open)
            #expect(snapshot.slotMoment(at: Self.instant.addingTimeInterval(8 * 3_600)) == .passed)
            #expect(snapshot.slotMoment(at: Self.instant.addingTimeInterval(-3_600)) == .ahead(minutes: 60))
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
            let store = TodayStore(recap: RecapStore())
            store.apply(preferences: preferences)
            await store.refresh()
            await store.weatherRead?.value

            let time = try #require(asked.all.last)
            #expect(time == Self.instant)
            #expect(store.snapshot?.walkWindowStart == nil)
            #expect(store.snapshot?.weather.slotStart == nil)
            #expect(store.snapshot?.slotMoment(at: Self.instant) == nil)
        }
    }
}
