import Foundation

/// The counters of the iPhone's outing across its pauses: steps, distance and
/// climb.
///
/// A pause splits the outing into segments. The pedometer and the altimeter
/// count each segment from zero, so the finished segments are banked and the
/// live one is added on top; what was counted during a pause is never banked.
nonisolated public struct OutingTally: Equatable, Sendable {
    private struct Counts: Equatable, Sendable {
        var steps = 0
        var distanceMeters: Double = 0
        var elevation = Elevation.zero
    }

    private var banked: Counts
    private var segment = Counts()
    /// The last fix of the live segment, when the distance is the route's.
    private var lastFix: Coordinate?
    /// A ride's distance is summed along the route rather than read from the
    /// pedometer (#750).
    public let countsDistanceAlongRoute: Bool

    /// A tally that starts from what an outing already counted: nothing at a
    /// start, the journal's figures for an outing taken back.
    public init(
        countsDistanceAlongRoute: Bool = false,
        steps: Int = 0,
        distanceMeters: Double = 0,
        elevation: Elevation = .zero
    ) {
        self.countsDistanceAlongRoute = countsDistanceAlongRoute
        banked = Counts(steps: steps, distanceMeters: distanceMeters, elevation: elevation)
    }

    public var steps: Int { banked.steps + segment.steps }
    public var distanceMeters: Double { banked.distanceMeters + segment.distanceMeters }
    public var elevation: Elevation { banked.elevation + segment.elevation }

    /// Opens a fresh live segment. A pause is not ridden: the distance along
    /// the route resumes from the next fix.
    public mutating func beginSegment() {
        segment = Counts()
        lastFix = nil
    }

    /// Folds the live segment into the banked totals.
    public mutating func bank() {
        banked.steps += segment.steps
        banked.distanceMeters += segment.distanceMeters
        banked.elevation += segment.elevation
        segment = Counts()
    }

    /// A pedometer reading, counted from the start of the live segment.
    public mutating func record(steps: Int, distanceMeters: Double) {
        segment.steps = steps
        segment.distanceMeters = distanceMeters
    }

    /// An altimeter reading, counted from the start of the live segment.
    /// `false` when it repeats the last one (#1479).
    public mutating func record(_ elevation: Elevation) -> Bool {
        guard elevation != segment.elevation else { return false }
        segment.elevation = elevation
        return true
    }

    /// A fix of the route: its step is added to a ride's distance. `false`
    /// when the distance is the pedometer's.
    public mutating func record(_ fix: Coordinate) -> Bool {
        guard countsDistanceAlongRoute else { return false }
        segment.distanceMeters += RouteDistance.step(from: lastFix, to: fix)
        lastFix = fix
        return true
    }

    /// Writes the totals on `session`.
    public func write(to session: inout SessionRecord) {
        session.steps = steps
        session.distanceMeters = distanceMeters
        session.elevationGainMeters = elevation.ascent
        session.elevationLossMeters = elevation.descent
    }
}
