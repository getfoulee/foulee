import Foundation
import FouleeDomain
import Testing

struct RouteKilometresTests {
    /// About 100 m a fix along a meridian.
    private static let step = 100.0 / 111_195

    private func leg(_ sport: SportID, from fix: Int, count: Int, secondsPerFix: TimeInterval, at start: Date) -> RouteSegment {
        let indices = fix..<(fix + count)
        return RouteSegment(
            id: UUID(),
            activity: RecordedActivity(sport: sport),
            coordinates: indices.map { Coordinate(latitude: 48 + Double($0) * Self.step, longitude: 2) },
            times: indices.indices.map { start.addingTimeInterval(Double($0 - fix) * secondsPerFix) }
        )
    }

    @Test func aKilometreAstrideTwoSportsHasBothParts() throws {
        let start = Date(timeIntervalSince1970: 0)
        // 1.5 km walking at 60 s a 100 m, then 1.2 km running at 30 s.
        let walk = leg(.walking, from: 0, count: 16, secondsPerFix: 60, at: start)
        let run = leg(.running, from: 15, count: 13, secondsPerFix: 30, at: start.addingTimeInterval(2_000))
        let kilometres = try #require(RouteKilometres.of([walk, run]))
        #expect(kilometres.splits.count == 2)
        let first = kilometres.splits[0]
        #expect(abs(first.duration - 600) < 2)
        let second = kilometres.splits[1]
        #expect(second.parts.map(\.activity) == [.walking, .running])
        let meters = second.parts.map(\.meters).reduce(0, +)
        let seconds = second.parts.map(\.duration).reduce(0, +)
        #expect(abs(meters - 1_000) < 1)
        #expect(abs(seconds - second.duration) < 1)
        // The pause between the legs counts for nothing: 500 m at 60 s, 500 m at 30 s.
        #expect(abs(second.duration - 450) < 3)
        let remainder = try #require(kilometres.remainder)
        #expect(abs(remainder.meters - 700) < 2)
        #expect(remainder.activity == .running)
    }

    @Test func aRouteWithoutTimesHasNoKilometres() {
        let segment = RouteSegment(
            id: UUID(),
            activity: RecordedActivity(sport: .walking),
            coordinates: (0..<30).map { Coordinate(latitude: 48 + Double($0) * Self.step, longitude: 2) }
        )
        #expect(RouteKilometres.of([segment]) == nil)
    }

    @Test func underAKilometreHasNoKilometres() {
        let short = leg(.walking, from: 0, count: 5, secondsPerFix: 60, at: Date(timeIntervalSince1970: 0))
        #expect(RouteKilometres.of([short]) == nil)
    }

    @Test("A ride has no kilometres, a triathlon's run has its own (#1230)")
    func onlyLegsOnFoot() throws {
        let start = Date(timeIntervalSince1970: 0)
        let ride = leg(.cycling, from: 0, count: 30, secondsPerFix: 15, at: start)
        #expect(RouteKilometres.of([ride]) == nil)
        let run = leg(.running, from: 29, count: 16, secondsPerFix: 30, at: start.addingTimeInterval(600))
        let kilometres = try #require(RouteKilometres.of([ride, run]))
        #expect(kilometres.splits.count == 1)
        #expect(kilometres.splits[0].parts.map(\.activity) == [.running])
    }
}
