import CoreLocation

/// The route of the iPhone's outing as the wrist is told of it (#1585).
///
/// The wrist is told the figures every few seconds. The route used to ride
/// along each time, whole, thinned again from its first fix: up to 1 500
/// points, about 25 KB, to say that nothing moved. Here the fixes are thinned
/// as they arrive (`FollowedRoute`), and the route is due only when it gained a
/// point since it was last told, or after `refreshInterval`: the last point
/// is where the walker is, and a message lost on the way is made up for.
nonisolated public struct RetoldRoute {
    /// The longest the wrist goes without the route while the outing runs.
    public static let refreshInterval: TimeInterval = 30

    private var followed = FollowedRoute()
    /// How many fixes the outing's route held when it was last taken.
    private var taken = 0
    private var toldCount = 0
    private var toldAt: Date?

    public init() {}

    /// Thin the fixes `route` gained since the last call. A route shorter
    /// than the one taken is another outing's: it starts again, and is due.
    public mutating func take(_ route: [Coordinate]) {
        if route.count < taken { (toldCount, toldAt) = (0, nil) }
        followed.follow(route)
        taken = route.count
    }

    /// The route to draw, thinned, as one portion of `activity`.
    public func portions(as activity: SessionActivity) -> [MirroredRoutePortion] {
        let coordinates = followed.coordinates.map { Coordinate(latitude: $0.latitude, longitude: $0.longitude) }
        return [MirroredRoutePortion(activity: activity, coordinates: coordinates)]
    }

    /// Whether the wrist is due the route at `now`.
    public func isDue(at now: Date) -> Bool {
        guard let toldAt else { return true }
        return followed.coordinates.count != toldCount || now.timeIntervalSince(toldAt) >= Self.refreshInterval
    }

    /// The route was told at `now`.
    public mutating func markTold(at now: Date) {
        toldCount = followed.coordinates.count
        toldAt = now
    }
}
