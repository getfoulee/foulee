import Dependencies
import FouleeDomain
import Foundation
import os

/// WeatherKit façade. `forecast(at:time:)` returns the forecast at the given
/// coordinate for the hour closest to `time`, mapped to the same
/// `WeatherSnapshot` shape the Today card consumes.
///
/// `time` is the start of the user's outing window. It used to be a fixed
/// 12:00 — fine while the reading sat in its own « Météo · 12 h » card, wrong
/// once it moved next to « Départ dans 3 h » on the hero, where it reads as the
/// weather *for the outing*.
nonisolated struct WeatherClient: Sendable {
    var forecast: @Sendable (_ at: Coordinate, _ time: Date) async throws -> WeatherSnapshot
}

nonisolated extension WeatherClient: DependencyKey {
    static let previewValue = WeatherClient(
        forecast: { _, _ in
            WeatherSnapshot(temperatureCelsius: 21, condition: "Ensoleillé", advice: "idéal", sky: .clear)
        }
    )

    static let testValue = WeatherClient(
        forecast: { _, _ in
            WeatherSnapshot(temperatureCelsius: 0, condition: "—", advice: "")
        }
    )
}

nonisolated extension DependencyValues {
    var weather: WeatherClient {
        get { self[WeatherClient.self] }
        set { self[WeatherClient.self] = newValue }
    }
}

nonisolated extension WeatherClient {
    /// `base`, asked at most once per half hour for one place and one hour
    /// (#1040): the home refreshes far more often than the weather changes.
    /// `base` is given the place to the hundredth of a degree, never the
    /// exact position.
    static func caching(_ base: WeatherClient, now: @escaping @Sendable () -> Date = { Date() }) -> WeatherClient {
        let cache = OSAllocatedUnfairLock(initialState: ForecastCache<WeatherSnapshot>())
        return WeatherClient { coordinate, time in
            if let kept = cache.withLock({ $0.value(at: coordinate, for: time, now: now()) }) { return kept }
            let fetched = try await base.forecast(ForecastCache<WeatherSnapshot>.place(coordinate), time)
            cache.withLock { $0.keep(fetched, at: coordinate, for: time, now: now()) }
            return fetched
        }
    }
}
