import CoreLocation

/// The iPhone's own route as its live map draws it: a `DrawnRoute` fed from
/// the outing's fixes, which only grow. Each new fix is thinned in once, so
/// a draw costs the points kept and not the whole outing again.
nonisolated public struct FollowedRoute {
    /// The points to draw, oldest first.
    public private(set) var coordinates: [CLLocationCoordinate2D] = []

    private var trace = DrawnRoute()
    /// How many of the outing's fixes `trace` already holds.
    private var followed = 0

    public init() {}

    /// Catches up with `route`: the fixes added since the last call are
    /// thinned in. A route shorter than the one followed belongs to another
    /// outing, and is followed from its start.
    public mutating func follow(_ route: [Coordinate]) {
        if route.count < followed { self = FollowedRoute() }
        guard route.count > followed else { return }
        for fix in route[followed...] {
            trace.append(CLLocation(latitude: fix.latitude, longitude: fix.longitude))
        }
        followed = route.count
        coordinates = trace.fixes.map(\.coordinate)
    }
}
