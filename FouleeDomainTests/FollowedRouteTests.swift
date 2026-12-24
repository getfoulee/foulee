import CoreLocation
import Testing
@testable import FouleeDomain

/// The iPhone's live route, thinned as the outing's fixes arrive.
@Suite("Followed route")
struct FollowedRouteTests {
    /// Fixes `metres` apart heading north from Paris: 1° of latitude is
    /// about 111 km.
    private func line(count: Int, metres: Double) -> [Coordinate] {
        (0..<count).map { Coordinate(latitude: 48.85 + Double($0) * metres / 111_195, longitude: 2.35) }
    }

    private func latitudes(_ route: FollowedRoute) -> [Double] {
        route.coordinates.map(\.latitude)
    }

    @Test("A route followed fix by fix is the one thinned in one go")
    func followsAsTheRouteGrows() {
        let fixes = line(count: 51, metres: 2)
        var live = FollowedRoute()
        for count in 1...fixes.count { live.follow(Array(fixes.prefix(count))) }

        var whole = FollowedRoute()
        whole.follow(fixes)
        #expect(latitudes(live) == latitudes(whole))
        // One point every ten metres over 100 m, both ends kept.
        #expect(live.coordinates.count == 11)
        #expect(live.coordinates.first?.latitude == fixes.first?.latitude)
        #expect(live.coordinates.last?.latitude == fixes.last?.latitude)
    }

    @Test("The same route again changes nothing")
    func sameRouteIsNotThinnedTwice() {
        let fixes = line(count: 20, metres: 12)
        var route = FollowedRoute()
        route.follow(fixes)
        route.follow(fixes)
        #expect(route.coordinates.count == fixes.count)
    }

    @Test("A shorter route is another outing's, followed from its start")
    func shorterRouteStartsAgain() {
        var route = FollowedRoute()
        route.follow(line(count: 20, metres: 12))
        route.follow([])
        #expect(route.coordinates.isEmpty)

        let next = [Coordinate(latitude: 45.76, longitude: 4.83), Coordinate(latitude: 45.77, longitude: 4.83)]
        route.follow(next)
        #expect(latitudes(route) == next.map(\.latitude))
    }
}
