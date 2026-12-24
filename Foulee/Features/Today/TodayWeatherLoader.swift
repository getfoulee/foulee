import Dependencies
import FouleeDomain
import Foundation
import Observation

/// The home's forecast: where the user is, and what WeatherKit says for the
/// hour of their time slot. Owned by `TodayStore`, which lays the answer into
/// its snapshot.
@Observable
final class TodayWeatherLoader {
    /// Tells the weather sheet a refused location from a silent WeatherKit (#611).
    private(set) var locationAccess = Access.unknown

    @ObservationIgnored
    @Dependency(\.location) private var location

    @ObservationIgnored
    @Dependency(\.weather) private var weather

    /// The store's clock, so the forecast is for the day the screen shows.
    @ObservationIgnored
    @Dependency(\.date) private var date

    /// No forecast: no location, WeatherKit down, or none read yet.
    nonisolated static var unavailable: WeatherSnapshot {
        WeatherSnapshot(temperatureCelsius: 0, condition: "—", advice: "")
    }

    /// The request under way and the time slot it is for.
    @ObservationIgnored private var inFlight: (windowStart: DateComponents?, read: Task<WeatherSnapshot?, Never>)?

    /// The forecast for the slot starting at `windowStart`, or nil when the
    /// position or WeatherKit doesn't answer. Asked again for the same slot
    /// while a request is under way, it waits for that one: two passes of the
    /// home that overlap call WeatherKit once (#1583).
    func forecast(windowStart: DateComponents?) async -> WeatherSnapshot? {
        if let inFlight, inFlight.windowStart == windowStart { return await inFlight.read.value }
        let read = Task { await self.read(windowStart: windowStart) }
        inFlight = (windowStart, read)
        let forecast = await read.value
        if inFlight?.read == read { inFlight = nil }
        return forecast
    }

    private func read(windowStart: DateComponents?) async -> WeatherSnapshot? {
        guard let coordinate = await location.currentLocation() else {
            // Read only when it matters: a fix already says it is granted.
            locationAccess = await location.access()
            return nil
        }
        locationAccess = .granted
        // Weather is non-critical and self-evident — its card just hides when
        // unavailable. Don't route a transient WeatherKit failure (rate limits,
        // flaky network) through `lastError`: that raises the Health-data banner
        // which wrongly tells the user to check their Santé permissions.
        return try? await weather.forecast(coordinate, Self.forecastTime(windowStart: windowStart, now: date.now))
    }

    /// The hour the forecast is for: today at the start of the time slot, or
    /// now without one (#931).
    private static func forecastTime(windowStart: DateComponents?, now: Date) -> Date {
        guard let windowStart else { return now }
        return Calendar.current.date(
            bySettingHour: windowStart.hour ?? 12,
            minute: windowStart.minute ?? 0,
            second: 0,
            of: now
        ) ?? now
    }
}
