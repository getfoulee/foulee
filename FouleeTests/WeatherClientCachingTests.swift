import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The home asks WeatherKit at most once per half hour and place (#1040).
@Suite("WeatherClient caching")
struct WeatherClientCachingTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let here = Coordinate(latitude: 44.8378, longitude: -0.5792)

    @Test("Refreshes within half an hour reuse the forecast")
    func reuses() async throws {
        let asked = LockedRef(0)
        let now = LockedRef(start)
        let client = WeatherClient.caching(
            WeatherClient { _, _ in
                asked.set(asked.value + 1)
                return WeatherSnapshot(temperatureCelsius: 18, condition: "Nuageux", advice: "")
            },
            now: { now.value }
        )
        _ = try await client.forecast(here, start)
        now.set(start.addingTimeInterval(10 * 60))
        let again = try await client.forecast(here, start)
        #expect(asked.value == 1)
        #expect(again.temperatureCelsius == 18)

        now.set(start.addingTimeInterval(31 * 60))
        _ = try await client.forecast(here, start)
        #expect(asked.value == 2)
    }

    @Test("WeatherKit is asked for the place to the hundredth of a degree, never the exact position (#1600)")
    func asksRoundedPlace() async throws {
        let asked = LockedRef<[Coordinate]>([])
        let client = WeatherClient.caching(
            WeatherClient { coordinate, _ in
                asked.set(asked.value + [coordinate])
                return WeatherSnapshot(temperatureCelsius: 18, condition: "Nuageux", advice: "")
            },
            now: { Date(timeIntervalSinceReferenceDate: 800_000_000) }
        )
        _ = try await client.forecast(here, start)
        #expect(asked.value == [Coordinate(latitude: 44.84, longitude: -0.58)])
    }

    @Test("A failed request is asked again at the next refresh")
    func failuresAreNotKept() async {
        struct Unavailable: Error {}
        let asked = LockedRef(0)
        let client = WeatherClient.caching(
            WeatherClient { _, _ in
                asked.set(asked.value + 1)
                throw Unavailable()
            },
            now: { Date(timeIntervalSinceReferenceDate: 800_000_000) }
        )
        _ = try? await client.forecast(here, start)
        _ = try? await client.forecast(here, start)
        #expect(asked.value == 2)
    }
}
