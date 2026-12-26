import FouleeDomain
import Testing
@testable import Foulee

/// The pastilles of a shared session's map (#1733).
@Suite("Share route map")
struct ShareRouteMapTests {
    /// About `kilometres` due north, a point every 100 m or so.
    private func ride(_ kilometres: Int) -> [[Coordinate]] {
        [(0...(kilometres * 10 + 1)).map { Coordinate(latitude: 44.84 + Double($0) * 0.0009, longitude: -0.58) }]
    }

    @Test("A long ride's picture marks the kilometres its detail's map marks")
    func longRideIsThinned() {
        let route = ride(80)
        let shown = ShareRouteMap.kilometres(along: route, hidingEnds: false)
        #expect(shown.map(\.number) == Array(stride(from: 5, through: 80, by: 5)))
        #expect(shown == RouteMarks.shown(along: route).kilometres)
    }

    @Test("Hiding the ends takes marks away without renumbering the others")
    func hiddenEndsKeepTheNumbers() {
        // The last kilometre is within 200 m of the finish.
        let shown = ShareRouteMap.kilometres(along: ride(80), hidingEnds: true)
        #expect(shown.map(\.number) == Array(stride(from: 5, through: 75, by: 5)))
    }

    @Test("A short outing's picture marks every kilometre")
    func shortOutingShowsAll() {
        #expect(ShareRouteMap.kilometres(along: ride(3), hidingEnds: false).map(\.number) == [1, 2, 3])
    }
}
