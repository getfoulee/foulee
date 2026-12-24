import CoreLocation
import Testing
@testable import FouleeDomain

/// The route a watch map draws, thinned as the fixes arrive.
@Suite("Drawn route")
struct DrawnRouteTests {
    /// Fixes `metres` apart heading north from Paris, one a second: 1° of
    /// latitude is about 111 km.
    private func line(count: Int, metres: Double) -> [CLLocation] {
        (0..<count).map { index in
            CLLocation(
                coordinate: CLLocationCoordinate2D(latitude: 48.85 + Double(index) * metres / 111_195, longitude: 2.35),
                altitude: 0,
                horizontalAccuracy: 5,
                verticalAccuracy: 5,
                timestamp: Date(timeIntervalSinceReferenceDate: Double(index))
            )
        }
    }

    @Test("Fixes closer than the spacing are dropped, the first and the last kept")
    func closeFixesAreDropped() throws {
        // A fix every 2 m over 100 m, thinned to about one every ten (just
        // under, so floating-point distance cannot flip the count).
        let fixes = line(count: 51, metres: 2)
        var route = DrawnRoute(spacing: 9, maximumPoints: 1_000)
        for fix in fixes { route.append(fix) }

        #expect(route.fixes.count == 11)
        #expect(route.fixes.first?.timestamp == fixes.first?.timestamp)
        #expect(route.fixes.last?.timestamp == fixes.last?.timestamp)
    }

    @Test("The last fix is where the wearer is, and gives way to the next")
    func lastFixFollowsTheWearer() {
        let fixes = line(count: 4, metres: 2)
        var route = DrawnRoute(spacing: 10, maximumPoints: 1_000)
        for fix in fixes.prefix(3) { route.append(fix) }
        #expect(route.fixes.map(\.timestamp) == [fixes[0].timestamp, fixes[2].timestamp])

        route.append(fixes[3])
        #expect(route.fixes.map(\.timestamp) == [fixes[0].timestamp, fixes[3].timestamp])
    }

    @Test("A long outing never draws more than the most points allowed")
    func longOutingStaysBounded() {
        // 12 000 fixes 8 m apart: a 96 km ride.
        var route = DrawnRoute(spacing: 10, maximumPoints: 500)
        let fixes = line(count: 12_000, metres: 8)
        for fix in fixes { route.append(fix) }

        #expect(route.fixes.count <= 500)
        #expect(route.fixes.count > 100)
        #expect(route.fixes.first?.timestamp == fixes.first?.timestamp)
        #expect(route.fixes.last?.timestamp == fixes.last?.timestamp)
        // Oldest first, as the map cuts it by sport.
        #expect(route.fixes.map(\.timestamp) == route.fixes.map(\.timestamp).sorted())
    }

    @Test("A route picked up after a relaunch is thinned the same way")
    func resumedRoute() {
        let fixes = line(count: 51, metres: 2)
        var live = DrawnRoute()
        for fix in fixes { live.append(fix) }

        #expect(DrawnRoute(fixes).fixes.map(\.timestamp) == live.fixes.map(\.timestamp))
        #expect(DrawnRoute([]).fixes.isEmpty)
    }
}
