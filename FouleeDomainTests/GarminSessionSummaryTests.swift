import Foundation
import Testing
@testable import FouleeDomain

/// The keys below are the contract with
/// `source/SessionMessage.mc` in getfoulee/garmin.
@Suite("Garmin session summary")
struct GarminSessionSummaryTests {
    /// The phone's clock: shortly after the message's dates.
    private static let now = Date(timeIntervalSince1970: 1_760_970_000)

    private static func decode(_ message: Any) -> GarminSessionSummary? {
        GarminSessionSummary.decode(message, now: now)
    }

    private static func message(_ overrides: [String: Any] = [:]) -> [String: Any] {
        [
            "t": "summary",
            "v": 1,
            "sport": "running",
            "start": 1_760_961_600,
            "end": 1_760_963_700,
            "duration": 1_800,
            "distanceM": 2_400,
            "ascentM": 120,
            "descentM": 115,
            "steps": 3_100,
        ].merging(overrides) { _, new in new }
    }

    @Test("The whole summary is read, typed")
    func fullMessage() throws {
        let summary = try #require(Self.decode(Self.message()))
        #expect(summary.activity == .running)
        #expect(summary.startedAt == Date(timeIntervalSince1970: 1_760_961_600))
        #expect(summary.endedAt == Date(timeIntervalSince1970: 1_760_963_700))
        #expect(summary.durationSeconds == 1_800)
        #expect(summary.distanceMeters == 2_400)
        #expect(summary.ascentMeters == 120)
        #expect(summary.descentMeters == 115)
        #expect(summary.steps == 3_100)
    }

    @Test("A watch on an older build sends no climb: 0, the outing kept")
    func withoutAscent() throws {
        var message = Self.message()
        message["ascentM"] = nil
        #expect(try #require(Self.decode(message)).ascentMeters == 0)
        #expect(try #require(Self.decode(Self.message(["ascentM": -5]))).ascentMeters == 0)
    }

    @Test("A watch on an older build sends no descent: 0, the outing kept")
    func withoutDescent() throws {
        var message = Self.message()
        message["descentM"] = nil
        #expect(try #require(Self.decode(message)).descentMeters == 0)
        #expect(try #require(Self.decode(Self.message(["descentM": -5]))).descentMeters == 0)
    }

    @Test("Version 2 names the sport with Garmin's numbers")
    func version2() throws {
        let hike = try #require(Self.decode(Self.message(["v": 2, "sport": 17, "subSport": 0])))
        #expect(hike.activity == .hiking)
        let strength = try #require(Self.decode(Self.message(["v": 2, "sport": 10, "subSport": 20])))
        #expect(strength.activity == .strength)
        // No sub-sport is the plain sport; a sport name is not a version 2 sport.
        var run = Self.message(["v": 2, "sport": 1])
        run["subSport"] = nil
        #expect(try #require(Self.decode(run)).activity == .running)
        #expect(try #require(Self.decode(Self.message(["v": 2]))).activity == .walking)
    }

    @Test("Another type, another version or no clock is refused whole")
    func refused() {
        #expect(Self.decode(Self.message(["t": "snapshot"])) == nil)
        #expect(Self.decode(Self.message(["v": 3])) == nil)
        #expect(Self.decode(Self.message(["v": 0])) == nil)
        #expect(Self.decode(Self.message(["start": 0])) == nil)
        #expect(Self.decode(Self.message(["end": 1_760_961_000])) == nil)
        #expect(Self.decode("summary") == nil)
    }

    @Test("Fields fall back instead of failing")
    func lenientFields() throws {
        let summary = try #require(Self.decode(Self.message([
            "sport": "swimming", "steps": "3100", "distanceM": -5, "duration": 99_999,
        ])))
        #expect(summary.activity == .walking)
        #expect(summary.steps == 0)
        #expect(summary.distanceMeters == 0)
        #expect(summary.durationSeconds == 2_100)
    }

    @Test("The route is read in degrees, from the watch's fixed point")
    func route() throws {
        let summary = try #require(Self.decode(Self.message([
            "route": [4_884_000, 235_000, 4_884_100, 235_050],
        ])))
        #expect(summary.route == [
            Coordinate(latitude: 48.84, longitude: 2.35),
            Coordinate(latitude: 48.841, longitude: 2.3505),
        ])
    }

    @Test("A malformed route costs the map, never the outing")
    func malformedRoute() throws {
        for route in [[4_884_000], [4_884_000, "east"] as [Any], [95_000_000, 0], "route"] as [Any] {
            let summary = try #require(Self.decode(Self.message(["route": route])))
            #expect(summary.route.isEmpty)
        }
        #expect(try #require(Self.decode(Self.message())).route.isEmpty)
    }

    @Test("A route past the ceiling costs the map, never the outing")
    func oversizedRoute() throws {
        let point = [4_884_000, 235_000]
        let atCeiling = try #require(Self.decode(Self.message(["route": Array(repeating: point, count: 128).flatMap(\.self)])))
        #expect(atCeiling.route.count == 128)
        let past = try #require(Self.decode(Self.message(["route": Array(repeating: point, count: 129).flatMap(\.self)])))
        #expect(past.route.isEmpty)
    }

    @Test("A summary stored before routes existed still reads back")
    func storedWithoutRoute() throws {
        let stored = Data("""
        {"activity":"walking","startedAt":0,"endedAt":1800,"durationSeconds":1800,"distanceMeters":2400,"steps":3100}
        """.utf8)
        let summary = try JSONDecoder().decode(GarminSessionSummary.self, from: stored)
        #expect(summary.steps == 3_100)
        #expect(summary.ascentMeters == 0)
        #expect(summary.descentMeters == 0)
        #expect(summary.route.isEmpty)
    }

    @Test("A start ahead of the phone's clock, or older than the horizon, is refused")
    func startOutOfBounds() {
        let soon = Self.now.timeIntervalSince1970 + ConnectIQField.clockSkew
        #expect(Self.decode(Self.message(["start": soon, "end": soon])) != nil)
        #expect(Self.decode(Self.message(["start": soon + 1, "end": soon + 1])) == nil)
        let tooOld = Self.now.timeIntervalSince1970 - GarminPendingOutings.horizon - 1
        #expect(Self.decode(Self.message(["start": tooOld, "end": tooOld + 1_800])) == nil)
    }

    @Test("An outing longer than a day is refused")
    func spanOutOfBounds() {
        let start = 1_760_961_600.0 - GarminSessionSummary.maximumSpan
        #expect(Self.decode(Self.message(["start": start, "end": 1_760_961_600])) != nil)
        #expect(Self.decode(Self.message(["start": start - 1, "end": 1_760_961_600])) == nil)
    }

    @Test("Steps, distance or climb past what an outing reaches are refused, never summed")
    func figuresOutOfBounds() {
        let ceilings: [(String, Int)] = [
            ("steps", GarminSessionSummary.maximumSteps),
            ("distanceM", GarminSessionSummary.maximumDistanceMeters),
            ("ascentM", GarminSessionSummary.maximumClimbMeters),
            ("descentM", GarminSessionSummary.maximumClimbMeters),
        ]
        for (key, ceiling) in ceilings {
            #expect(Self.decode(Self.message([key: ceiling])) != nil, "\(key)")
            #expect(Self.decode(Self.message([key: ceiling + 1])) == nil, "\(key)")
            #expect(Self.decode(Self.message([key: Double(Int.max)])) == nil, "\(key)")
        }
    }
}
