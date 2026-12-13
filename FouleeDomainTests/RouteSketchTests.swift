import CoreGraphics
import Foundation
import Testing
@testable import FouleeDomain

/// A route drawn without a map, for a shared picture (#1052).
@Suite("RouteSketch")
struct RouteSketchTests {
    private let size = CGSize(width: 200, height: 100)

    @Test("A route fits the frame, north up")
    func fits() throws {
        let legs = [[
            Coordinate(latitude: 44.80, longitude: -0.60),
            Coordinate(latitude: 44.81, longitude: -0.58),
        ]]
        let line = try #require(RouteSketch.lines(of: legs, fitting: size).first)
        #expect(line.count == 2)
        #expect(line.allSatisfy { (0...size.width).contains($0.x) && (0...size.height).contains($0.y) })
        // The second point is further north: higher on the picture.
        #expect(line[1].y < line[0].y)
        #expect(line[1].x > line[0].x)
    }

    @Test("No route, no line")
    func empty() {
        #expect(RouteSketch.lines(of: [], fitting: size).isEmpty)
        #expect(RouteSketch.lines(of: [[]], fitting: size).isEmpty)
    }
}
