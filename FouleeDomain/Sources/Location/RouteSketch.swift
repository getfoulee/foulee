import CoreGraphics
import Foundation

/// A route drawn without a map (#1052): for a picture rendered off screen,
/// where map tiles never load. Each leg becomes a line of points that fits
/// `size`, north up, its proportions kept.
nonisolated public enum RouteSketch {
    public static func lines(of legs: [[Coordinate]], fitting size: CGSize) -> [[CGPoint]] {
        let all = legs.flatMap(\.self)
        guard let first = all.first, size.width > 0, size.height > 0 else { return [] }
        // A degree of longitude shrinks with the latitude.
        let shrink = cos(first.latitude * .pi / 180)
        let xs = all.map { $0.longitude * shrink }
        let ys = all.map(\.latitude)
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else { return [] }
        let span = max(maxX - minX, maxY - minY, .ulpOfOne)
        let scale = min(size.width, size.height) / span
        let offsetX = (size.width - (maxX - minX) * scale) / 2
        let offsetY = (size.height - (maxY - minY) * scale) / 2
        return legs.map { leg in
            leg.map { point in
                CGPoint(
                    x: offsetX + (point.longitude * shrink - minX) * scale,
                    y: offsetY + (maxY - point.latitude) * scale
                )
            }
        }
    }
}
