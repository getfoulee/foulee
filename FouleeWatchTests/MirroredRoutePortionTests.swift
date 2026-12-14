import CoreLocation
import FouleeDomain
import Testing
@testable import FouleeWatch

/// The « Plan » page's portions as the phone gets them (issue #334).
@Suite("Mirrored route portions")
struct MirroredRoutePortionTests {
    /// Points `metres` apart heading north from Paris — 1° of latitude is about
    /// 111 km, so the spacing is exact enough to test thresholds against.
    private func line(count: Int, metres: Double) -> [CLLocationCoordinate2D] {
        (0..<count).map {
            CLLocationCoordinate2D(latitude: 48.85 + Double($0) * metres / 111_195, longitude: 2.35)
        }
    }

    @Test("However long the outing, the route stays under its ceiling")
    func aLongOutingIsCapped() {
        // 40 km with a fix every 5 m: 8 000 fixes, far past the ceiling.
        let portion = WatchRoutePortion(id: UUID(), activity: .running, coordinates: line(count: 8_000, metres: 5))
        let mirrored = MirroredRoutePortion.mirrored([portion])
        let points = mirrored.reduce(0) { $0 + $1.coordinates.count }
        #expect(points <= MirroredRoutePortion.maximumPoints + 1)
        #expect(points > MirroredRoutePortion.maximumPoints / 2)
    }

    @Test("Each portion keeps its sport, and junctions still meet")
    func portionsKeepTheirSportAndJunctions() {
        let walk = line(count: 30, metres: 5)
        let run = [walk[walk.count - 1]] + line(count: 30, metres: 5).map {
            CLLocationCoordinate2D(latitude: $0.latitude + 0.002, longitude: $0.longitude)
        }
        let mirrored = MirroredRoutePortion.mirrored([
            WatchRoutePortion(id: UUID(), activity: .walking, coordinates: walk),
            WatchRoutePortion(id: UUID(), activity: .running, coordinates: run)
        ])
        #expect(mirrored.map(\.activity) == [.walking, .running])
        #expect(mirrored[0].coordinates.last == mirrored[1].coordinates.first)
    }
}
