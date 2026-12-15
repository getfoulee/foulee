import FouleeDomain
import Foundation
import Testing

@Suite("Shared route")
struct SharedRouteTests {
    /// A straight line north, a point every 10 m or so, `count` points long.
    private func line(_ count: Int, from start: Int = 0) -> [Coordinate] {
        (start..<(start + count)).map { Coordinate(latitude: 48.85 + Double($0) * 0.00009, longitude: 2.35) }
    }

    @Test("The first and last 200 m are left out")
    func hidesEnds() throws {
        let route = [line(101)]  // about 1 km
        let shown = try #require(SharedRoute.hidingEnds(of: route).first)
        let first = try #require(shown.first)
        let last = try #require(shown.last)
        let start = try #require(route[0].first)
        let end = try #require(route[0].last)
        #expect(RouteDistance.meters(from: start, to: first) >= 200)
        #expect(RouteDistance.meters(from: last, to: end) >= 200)
    }

    @Test("Across legs, the ends are measured along the whole route")
    func acrossLegs() {
        let route = [line(15), line(86, from: 15)]
        let shown = SharedRoute.hidingEnds(of: route)
        // The first leg, 140 m, is wholly inside the hidden start.
        #expect(shown.map(\.isEmpty) == [true, false])
    }

    @Test("A route shorter than both ends shows nothing")
    func tooShort() {
        #expect(SharedRoute.hidingEnds(of: [line(30)]) == [[]])
    }

    @Test("Pastilles past the hidden finish are dropped")
    func kilometres() {
        // About 2.14 km: the second kilometre is within 200 m of the finish.
        #expect(SharedRoute.visibleKilometres(of: [line(215)]) == 1)
    }
}
