import Foundation
import Testing
@testable import FouleeDomain

/// The route of the iPhone's outing, told to the wrist when it grew (#1585).
@Suite("Retold route")
struct RetoldRouteTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// Fixes `metres` apart heading north from Paris: 1° of latitude is
    /// about 111 km.
    private func line(count: Int, metres: Double) -> [Coordinate] {
        (0..<count).map { Coordinate(latitude: 48.85 + Double($0) * metres / 111_195, longitude: 2.35) }
    }

    @Test("The route is due the first time, then only once it gained a point")
    func dueWhenItGrew() {
        let fixes = line(count: 30, metres: 2)
        var route = RetoldRoute()
        route.take(Array(fixes.prefix(2)))
        #expect(route.isDue(at: start))
        route.markTold(at: start)

        // Two more metres: the last point moved, the route did not grow.
        route.take(Array(fixes.prefix(3)))
        #expect(!route.isDue(at: start.addingTimeInterval(3)))

        // Past the spacing, a point is kept and the next one follows it.
        route.take(fixes)
        #expect(route.isDue(at: start.addingTimeInterval(6)))
        route.markTold(at: start.addingTimeInterval(6))
        #expect(!route.isDue(at: start.addingTimeInterval(9)))
    }

    @Test("A route that stands still is told again after the refresh interval")
    func refreshed() {
        var route = RetoldRoute()
        route.take(line(count: 2, metres: 2))
        route.markTold(at: start)
        #expect(!route.isDue(at: start.addingTimeInterval(RetoldRoute.refreshInterval - 1)))
        #expect(route.isDue(at: start.addingTimeInterval(RetoldRoute.refreshInterval)))
    }

    @Test("The fixes are thinned as they arrive, the first and the last kept")
    func thinned() throws {
        let fixes = line(count: 51, metres: 2)
        var route = RetoldRoute()
        for count in 1...fixes.count { route.take(Array(fixes.prefix(count))) }

        let portion = try #require(route.portions(as: .running).first)
        #expect(portion.activity == .running)
        // 100 m at a point every ten metres or so, far fewer than 51.
        #expect((9...13).contains(portion.coordinates.count))
        #expect(portion.coordinates.first == fixes.first)
        #expect(portion.coordinates.last == fixes.last)
    }

    @Test("A shorter route is another outing's: it starts again")
    func anotherOuting() throws {
        var route = RetoldRoute()
        route.take(line(count: 40, metres: 20))
        route.markTold(at: start)

        let other = [Coordinate(latitude: 45.76, longitude: 4.83)]
        route.take(other)
        #expect(route.portions(as: .walking).first?.coordinates == other)
        #expect(route.isDue(at: start))
    }
}
