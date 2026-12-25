import Foundation

/// What a shared picture may show of a route (#1237): with « Départ et
/// arrivée masqués », the first and last `hiddenEndMeters` are left out, of
/// the line and of the map's frame alike, so a session that starts at home
/// does not show it.
///
/// Two cuts, both needed (#1452): along the route, so the line never starts
/// at the door, and around the first and last points as the crow flies, so a
/// loop that passes the door again, laps of the block or GPS drift while
/// waiting on the doorstep never draw it either.
nonisolated public enum SharedRoute {
    public static let hiddenEndMeters: Double = 200

    /// `paths` without their first and last `meters` along the whole route,
    /// nor any point within `meters` of the route's first or last point. One
    /// entry for each path given, in order, so a leg keeps its sport; each
    /// holds the leg's visible stretches, split where a hidden point was
    /// left out so no line crosses a hidden area. A path inside a hidden end
    /// comes back with no stretch, and every one does for a route shorter
    /// than both ends together.
    public static func hidingEnds(of paths: [[Coordinate]], meters: Double = hiddenEndMeters) -> [[[Coordinate]]] {
        let along = distances(along: paths)
        guard let total = along.last?.last, total > 2 * meters,
              let ends = ends(of: paths) else { return paths.map { _ in [] } }
        return zip(paths, along).map { path, distances in
            var stretches: [[Coordinate]] = [[]]
            for (point, distance) in zip(path, distances) {
                if distance >= meters, distance <= total - meters, !isNear(point, ends, meters: meters) {
                    stretches[stretches.count - 1].append(point)
                } else if stretches[stretches.count - 1].isEmpty == false {
                    stretches.append([])
                }
            }
            return stretches.filter { !$0.isEmpty }
        }
    }

    /// The kilometre pastilles that stay in view once the ends are hidden:
    /// none past the hidden finish, none within `meters` of the first or last
    /// point. `marks` are one per kilometre along `paths`, the first at 1 km,
    /// or one per mile where `units` counts in miles.
    public static func hidingEnds(
        of marks: [RouteMarks.Mark],
        along paths: [[Coordinate]],
        meters: Double = hiddenEndMeters,
        units: UnitSystem = .current
    ) -> [RouteMarks.Mark] {
        guard let total = distances(along: paths).last?.last, let ends = ends(of: paths) else { return [] }
        return zip(marks, 1...).compactMap { mark, kilometre in
            let distance = Double(kilometre) * units.distance.meters
            guard distance >= meters, distance <= total - meters, !isNear(mark.coordinate, ends, meters: meters) else {
                return nil
            }
            return mark
        }
    }

    /// The route's first and last points.
    private static func ends(of paths: [[Coordinate]]) -> (start: Coordinate, finish: Coordinate)? {
        guard let start = paths.lazy.compactMap(\.first).first,
              let finish = paths.reversed().lazy.compactMap(\.last).first else { return nil }
        return (start, finish)
    }

    /// Whether `point` lies within `meters` of either end, as the crow flies.
    private static func isNear(_ point: Coordinate, _ ends: (start: Coordinate, finish: Coordinate), meters: Double) -> Bool {
        RouteDistance.meters(from: ends.start, to: point) < meters || RouteDistance.meters(from: ends.finish, to: point) < meters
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
