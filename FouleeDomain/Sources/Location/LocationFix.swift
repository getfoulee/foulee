@preconcurrency import CoreLocation
import Foundation

/// A fix as a route journal writes it (#1015): what Santé keeps of a
/// `CLLocation`, on the watch and on the iPhone (#1046).
nonisolated public struct LocationFix: Codable, Equatable, Sendable {
    var latitude, longitude, altitude: Double
    var horizontalAccuracy, verticalAccuracy, course, speed: Double
    var timestamp: Date

    public init(_ location: CLLocation) {
        latitude = location.coordinate.latitude
        longitude = location.coordinate.longitude
        altitude = location.altitude
        horizontalAccuracy = location.horizontalAccuracy
        verticalAccuracy = location.verticalAccuracy
        course = location.course
        speed = location.speed
        timestamp = location.timestamp
    }

    /// A fix known by its place alone, for a preview or a capture.
    public init(_ coordinate: Coordinate) {
        self.init(CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
    }

    /// Where the fix is, all a map draws of it.
    public var coordinate: Coordinate { Coordinate(latitude: latitude, longitude: longitude) }

    public var location: CLLocation {
        CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
            altitude: altitude,
            horizontalAccuracy: horizontalAccuracy,
            verticalAccuracy: verticalAccuracy,
            course: course,
            speed: speed,
            timestamp: timestamp
        )
    }
}
