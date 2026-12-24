@preconcurrency import CoreLocation
import FouleeDomain
import Foundation

/// A fix as the watch's route journal writes it (#1015): what Santé keeps of
/// a `CLLocation`.
nonisolated struct LocationFix: Codable, Sendable {
    var latitude, longitude, altitude: Double
    var horizontalAccuracy, verticalAccuracy, course, speed: Double
    var timestamp: Date

    init(_ location: CLLocation) {
        latitude = location.coordinate.latitude
        longitude = location.coordinate.longitude
        altitude = location.altitude
        horizontalAccuracy = location.horizontalAccuracy
        verticalAccuracy = location.verticalAccuracy
        course = location.course
        speed = location.speed
        timestamp = location.timestamp
    }

    var location: CLLocation {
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

/// The watch's route journal: whole locations, in the app's own container.
typealias LocationJournal = RouteJournal<LocationFix>

nonisolated extension RouteJournal where Fix == LocationFix {
    static var live: LocationJournal {
        LocationJournal(directory: URL.applicationSupportDirectory.appending(path: "RouteJournal", directoryHint: .isDirectory))
    }
}
