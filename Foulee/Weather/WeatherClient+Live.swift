@preconcurrency import CoreLocation
import Foundation
import WeatherKit

// Read by swift-dependencies from any thread.
nonisolated extension WeatherClient {
    /// Real WeatherKit-backed implementation, kept half an hour per place
    /// and hour (#1040).
    static let liveValue = WeatherClient.caching(fetching)

    /// Asks WeatherKit for the current and hourly forecasts only, and picks
    /// the hour closest to `target`.
    private static let fetching = WeatherClient(
        forecast: { coordinate, target in
            let location = CLLocation(
                latitude: coordinate.latitude,
                longitude: coordinate.longitude
            )
            let (current, hourly) = try await WeatherService.shared.weather(for: location, including: .current, .hourly)
            let hour = hourly.forecast.min { lhs, rhs in
                abs(lhs.date.timeIntervalSince(target)) < abs(rhs.date.timeIntervalSince(target))
            } ?? hourly.forecast.first

            let temp = hour?.temperature.converted(to: .celsius).value
                ?? current.temperature.converted(to: .celsius).value
            let condition = hour?.condition ?? current.condition
            let summary = WeatherSummary.describe(
                condition: condition,
                temperatureCelsius: temp
            )
            return WeatherSnapshot(
                temperatureCelsius: Int(temp.rounded()),
                condition: summary.label,
                advice: summary.advice,
                sky: summary.sky
            )
        }
    )
}
