import CoreLocation

/// An outing's route as a watch map draws it: thinned as the fixes arrive,
/// so drawing it never costs more than `maximumPoints`, however long the
/// outing. A fix a second over a 100 km ride is 12 000 points; a map on a
/// wrist loses nothing at one every ten metres.
///
/// The rules of `MirroredRoutePortion.thinning`, which thins the same route
/// for the other device's map, applied one fix at a time instead of to the
/// whole route at each draw: a fix is kept once it is `spacing` from the last
/// one kept, the spacing doubles when the route outgrows `maximumPoints`, and
/// the last fix is always there, since it is where the wearer is.
///
/// Whole `CLLocation`s: the map cuts the route by sport at each fix's time.
nonisolated public struct DrawnRoute {
    /// The fixes to draw, oldest first.
    public private(set) var fixes: [CLLocation] = []

    private var spacing: CLLocationDistance
    private let maximumPoints: Int
    /// The last fix is closer than `spacing` to the one kept before it: the
    /// next fix takes its place.
    private var endsOnPassingFix = false

    public init(
        spacing: CLLocationDistance = MirroredRoutePortion.minimumSpacing,
        maximumPoints: Int = MirroredRoutePortion.maximumPoints
    ) {
        self.spacing = spacing
        self.maximumPoints = max(2, maximumPoints)
    }

    /// A route already under way, picked up after a relaunch.
    public init(_ fixes: [CLLocation]) {
        self.init()
        for fix in fixes { append(fix) }
    }

    public mutating func append(_ fix: CLLocation) {
        if endsOnPassingFix { fixes.removeLast() }
        endsOnPassingFix = fixes.last.map { fix.distance(from: $0) < spacing } ?? false
        fixes.append(fix)
        if fixes.count > maximumPoints { widen() }
    }

    /// Past `maximumPoints`: twice the spacing, and the route thinned again
    /// to it. Rare: each time doubles the distance to the next one.
    private mutating func widen() {
        spacing *= 2
        let kept = fixes
        fixes = []
        endsOnPassingFix = false
        for fix in kept { append(fix) }
    }
}
