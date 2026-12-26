import FouleeDomain
import Foundation
import Testing

@Suite("Shared route")
struct SharedRouteTests {
    /// A straight line north, a point every 10 m or so, `count` points long.
    private func line(_ count: Int, from start: Int = 0) -> [Coordinate] {
        (start..<(start + count)).map { Coordinate(latitude: 48.85 + Double($0) * 0.00009, longitude: 2.35) }
    }

    /// Every point shown, across legs and stretches.
    private func shown(_ route: [[Coordinate]]) -> [Coordinate] {
        SharedRoute.hidingEnds(of: route).flatMap { $0.flatMap(\.self) }
    }

    @Test("The first and last 200 m are left out")
    func hidesEnds() throws {
        let route = [line(101)]  // about 1 km
        let shown = shown(route)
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

    @Test("A loop that passes the start again hides it there too, and splits the line")
    func loopPastStart() throws {
        // Out 1 km north, back to the start, then 1 km north again.
        let out = line(101)
        let route = [out + out.reversed() + out]
        let start = try #require(out.first)
        let shown = shown(route)
        #expect(!shown.isEmpty)
        #expect(shown.allSatisfy { RouteDistance.meters(from: start, to: $0) >= 200 })
        let stretches = try #require(SharedRoute.hidingEnds(of: route).first)
        // Up, down and up again, each cut short by the start and the finish.
        #expect(stretches.count == 3)
    }

    @Test("GPS drift on the doorstep does not use up the hidden start")
    func doorstepDrift() throws {
        // Thirty fixes wandering about 40 m around the door, then 1 km north.
        let door = Coordinate(latitude: 48.85, longitude: 2.35)
        let drift = (0..<30).map { index in
            Coordinate(
                latitude: door.latitude + (index.isMultiple(of: 2) ? 0.00036 : -0.00036),
                longitude: door.longitude
            )
        }
        let route = [[door] + drift + line(101)]
        let shown = shown(route)
        let first = try #require(shown.first)
        #expect(shown.allSatisfy { RouteDistance.meters(from: door, to: $0) >= 200 })
        #expect(RouteDistance.meters(from: door, to: first) >= 200)
    }

    @Test("Pastilles past the hidden finish are dropped")
    func kilometres() {
        // About 2.14 km: the second kilometre is within 200 m of the finish.
        let route = [line(215)]
        let marks = RouteMarks.shown(along: route).kilometres
        #expect(SharedRoute.hidingEnds(of: marks, along: route).count == 1)
    }

    @Test("A pastille that falls by the start of a loop is dropped")
    func kilometreByStart() throws {
        // Out 550 m and back, then 1.5 km north: kilometre 1 is 100 m from the start.
        let out = line(56)
        let route = [out + out.reversed() + line(150)]
        let marks = RouteMarks.shown(along: route).kilometres
        try #require(marks.count == 2)
        let shown = SharedRoute.hidingEnds(of: marks, along: route)
        #expect(shown == [marks[1]])
        // It keeps its number: the first one shown is kilometre 2.
        #expect(shown.map(\.number) == [2])
    }
}
