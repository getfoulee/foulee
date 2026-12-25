import Foundation

/// An outing's kilometres read back from its route (#1213): each fix's time
/// and place, each leg's sport, cut the way the watch cuts them live (#1179)
/// — the same `SplitRecorder`, so a kilometre astride two sports has its two
/// parts, each with its own distance and pace.
///
/// Nothing of a split is stored: the route is, and it is cut again each time
/// it is read, in miles where the region counts in miles (#1672).
nonisolated public struct RouteKilometres: Equatable, Sendable {
    /// The started kilometre after the last whole one.
    public struct Remainder: Equatable, Sendable {
        public var meters: Double
        public var activity: SessionActivity?
    }

    public let splits: [KilometreSplit]
    public let remainder: Remainder?
    /// The system the route was cut in: its splits are one of its distance
    /// unit long.
    public let units: UnitSystem

    /// How much of the row's width each kilometre's bar takes, 0…1, by the
    /// kilometre's number: its time over the slowest kilometre's, so the
    /// slow kilometre is the long bar and a steady run draws even ones.
    public var barShares: [Int: Double] {
        guard let slowest = splits.map(\.duration).max(), slowest > 0 else { return [:] }
        return Dictionary(splits.map { ($0.kilometre, min(1, max(0, $0.duration / slowest))) }, uniquingKeysWith: { first, _ in first })
    }

    /// `nil` without a dated route, or for a route under a kilometre: nothing
    /// a kilometre list could tell. Only the legs on foot count (#1230): a
    /// ride's kilometres say nothing, a triathlon's run says its own.
    public static func of(_ route: [RouteSegment], units: UnitSystem = .current) -> RouteKilometres? {
        var recorder = SplitRecorder(units: units)
        var distance = 0.0
        var elapsedBefore: TimeInterval = 0
        var lastActivity: SessionActivity?
        for segment in route where segment.times.count == segment.coordinates.count
            && segment.activity.sport?.descriptor.family == .onFoot {
            guard let start = segment.times.first, let end = segment.times.last else { continue }
            let activity = segment.activity.sport.flatMap(SessionActivity.init(sport:))
            lastActivity = activity ?? lastActivity
            var previous: Coordinate?
            for (coordinate, time) in zip(segment.coordinates, segment.times) {
                distance += RouteDistance.step(from: previous, to: coordinate)
                previous = coordinate
                // The time between two legs is no one's: each leg's clock
                // starts where the previous one stopped.
                recorder.record(
                    distanceMeters: distance,
                    elapsed: elapsedBefore + time.timeIntervalSince(start),
                    activity: activity
                )
            }
            elapsedBefore += end.timeIntervalSince(start)
        }
        guard !recorder.splits.isEmpty else { return nil }
        let left = distance - Double(recorder.splits.count) * units.distance.meters
        return RouteKilometres(
            splits: recorder.splits,
            remainder: left >= 50 ? Remainder(meters: left, activity: lastActivity) : nil,
            units: units
        )
    }
}
