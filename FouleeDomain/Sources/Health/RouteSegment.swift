import Foundation

/// One leg's stretch of the route, and the sport it was done as (issue #319).
///
/// The detail map draws one line per segment, each in its activity's colour,
/// so walk → run → walk reads on the map the way it reads on the timeline.
nonisolated public struct RouteSegment: Equatable, Sendable, Identifiable {
    /// The leg's workout id — one segment per leg, never more.
    public var id: UUID
    public var activity: RecordedActivity
    public var coordinates: [Coordinate]
    /// The top speed along it, from the GPS (#904): `RouteSpeed.maximumKmh`.
    public var maxSpeedKmh: Double?
    /// When each fix was taken, one per coordinate (#1213); empty when unknown.
    public var times: [Date] = []

    /// The workouts whose routes make up `summary`'s map: every leg of a
    /// regrouped outing (#317), or the session itself.
    ///
    /// A leg whose route is missing — recorded indoors, location refused, lost
    /// to a crash — is simply absent from the result, which leaves a **gap** on
    /// the map. Joining its neighbours across it would draw a straight line
    /// nobody walked.
    public static func sources(of summary: WorkoutSummary) -> [WorkoutSummary] {
        summary.legs.isEmpty ? [summary] : summary.legs
    }

    public init(
        id: UUID,
        activity: RecordedActivity,
        coordinates: [Coordinate],
        maxSpeedKmh: Double? = nil,
        times: [Date] = []
    ) {
        self.id = id
        self.activity = activity
        self.coordinates = coordinates
        self.maxSpeedKmh = maxSpeedKmh
        self.times = times
    }
}

/// The top speed of a route, from the speeds its GPS fixes carry (#904).
nonisolated public enum RouteSpeed {
    /// A fix whose speed is less certain than this, in m/s, is left out.
    static let maximumSpeedAccuracy: Double = 2
    /// Faster than this, 250 km/h, is a GPS jump, not a skier.
    static let ceiling: Double = 70

    /// One fix's speed and how sure the GPS is of it, both in m/s; either
    /// negative when the GPS did not say.
    public struct Reading: Equatable, Sendable {
        public var speed: Double
        public var accuracy: Double

        public init(speed: Double, accuracy: Double) {
            self.speed = speed
            self.accuracy = accuracy
        }
    }

    /// The highest speed held over three fixes in a row, in km/h: the median
    /// of each three, so that one fix off the mark is never the top speed.
    /// `nil` under three usable fixes.
    public static func maximumKmh(of readings: [Reading]) -> Double? {
        let speeds = readings
            .filter { $0.speed >= 0 && $0.speed < ceiling && $0.accuracy >= 0 && $0.accuracy <= maximumSpeedAccuracy }
            .map(\.speed)
        guard speeds.count >= 3 else { return nil }
        let held = (1..<speeds.count - 1).map { [speeds[$0 - 1], speeds[$0], speeds[$0 + 1]].sorted()[1] }
        return held.max().map { $0 * 3.6 }
    }
}
