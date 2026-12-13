import Foundation
import Testing
@testable import FouleeDomain

/// One forecast per half hour, place and hour (#1040).
@Suite("ForecastCache")
struct ForecastCacheTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let bordeaux = Coordinate(latitude: 44.8378, longitude: -0.5792)

    @Test("A forecast is kept for half an hour")
    func keptForHalfAnHour() {
        var cache = ForecastCache<Int>()
        cache.keep(12, at: bordeaux, for: now, now: now)
        #expect(cache.value(at: bordeaux, for: now, now: now.addingTimeInterval(29 * 60)) == 12)
        #expect(cache.value(at: bordeaux, for: now, now: now.addingTimeInterval(30 * 60)) == nil)
    }

    @Test("A few metres away is the same place; another town is not")
    func place() {
        var cache = ForecastCache<Int>()
        cache.keep(12, at: bordeaux, for: now, now: now)
        let nextStreet = Coordinate(latitude: 44.8380, longitude: -0.5790)
        let arcachon = Coordinate(latitude: 44.6586, longitude: -1.1689)
        #expect(cache.value(at: nextStreet, for: now, now: now) == 12)
        #expect(cache.value(at: arcachon, for: now, now: now) == nil)
    }

    @Test("Another hour of the day is another forecast")
    func hour() {
        var cache = ForecastCache<Int>()
        cache.keep(12, at: bordeaux, for: now, now: now)
        #expect(cache.value(at: bordeaux, for: now.addingTimeInterval(3 * 3_600), now: now) == nil)
    }
}
