import Foundation

/// What a shared picture may show of a route (#1237): with « Départ et
/// arrivée masqués », the first and last `hiddenEndMeters` are left out, of
/// the line and of the map's frame alike, so a session that starts at home
/// does not show it.
nonisolated public enum SharedRoute {
    public static let hiddenEndMeters: Double = 200

    /// `paths` without their first and last `meters`, measured along the
    /// whole route. One path for each given, in order, so a leg keeps its
    /// sport; a path inside a hidden end comes back empty, and every one does
    /// for a route shorter than both ends together.
    public static func hidingEnds(of paths: [[Coordinate]], meters: Double = hiddenEndMeters) -> [[Coordinate]] {
        let along = distances(along: paths)
        guard let total = along.last?.last, total > 2 * meters else { return paths.map { _ in [] } }
        return zip(paths, along).map { path, distances in
            zip(path, distances).filter { $0.1 >= meters && $0.1 <= total - meters }.map(\.0)
        }
    }

    /// How many kilometre pastilles stay in view once the ends are hidden.
    public static func visibleKilometres(of paths: [[Coordinate]], meters: Double = hiddenEndMeters) -> Int {
        guard let total = distances(along: paths).last?.last, total > meters else { return 0 }
        return Int((total - meters) / 1_000)
    }

    /// The distance from the start to each point, across every path.
    private static func distances(along paths: [[Coordinate]]) -> [[Double]] {
        var covered = 0.0
        var previous: Coordinate?
        return paths.map { path in
            path.map { point in
                if let previous { covered += RouteDistance.meters(from: previous, to: point) }
                previous = point
                return covered
            }
        }
    }
}
