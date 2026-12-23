@preconcurrency import CoreLocation
import FouleeDomain
import Foundation

/// The outing's fixes, written to a file as they come (#1015), so a session
/// the watch picks up after a crash keeps the route walked before it. Santé
/// only gets the route when each leg is saved.
///
/// One file per outing in the app's own container — nothing leaves the
/// watch, no other process reads it — one fix per line, appended. Cleared
/// when an outing starts afresh or is put away.
nonisolated struct RouteJournal: Sendable {
    let directory: URL

    static let live = RouteJournal(
        directory: URL.applicationSupportDirectory.appending(path: "RouteJournal", directoryHint: .isDirectory)
    )

    /// A fix as it is written: what Santé keeps of a `CLLocation`.
    private struct Fix: Codable {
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

    private func file(of outing: UUID) -> URL {
        directory.appending(path: "\(outing.uuidString).jsonl")
    }

    /// How many fixes are written at once (#1481): one opening of the file
    /// every ten seconds or so rather than every fix. A crash loses at most
    /// these few from the journal; the route on screen keeps them.
    static let batchSize = 5

    /// Adds `fixes` to the outing's file, off the main actor (#1481).
    @concurrent
    func write(_ fixes: [CLLocation], to outing: UUID) async {
        append(fixes, to: outing)
    }

    /// Adds `fixes` to the outing's file, in one write. A write that fails
    /// costs those fixes after a crash only, logged; the route on screen and
    /// in Santé keeps them.
    func append(_ fixes: [CLLocation], to outing: UUID) {
        guard !fixes.isEmpty else { return }
        do {
            let encoder = JSONEncoder()
            var line = Data()
            for fix in fixes {
                line.append(try encoder.encode(Fix(fix)))
                line.append(0x0A)
            }
            let url = file(of: outing)
            guard let handle = try? FileHandle(forWritingTo: url) else {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try line.write(to: url, options: .completeFileProtectionUntilFirstUserAuthentication)
                return
            }
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: line)
        } catch {
            FouleeLog.route.error("tracé non gardé pour une reprise : \(error.localizedDescription, privacy: .public)")
        }
    }

    /// The fixes kept for `outing`, oldest first; none without a file. A
    /// line cut short by the crash is skipped.
    func fixes(of outing: UUID) -> [CLLocation] {
        guard let data = try? Data(contentsOf: file(of: outing)) else { return [] }
        let decoder = JSONDecoder()
        return data.split(separator: 0x0A).compactMap { try? decoder.decode(Fix.self, from: Data($0)).location }
    }

    /// Forgets every outing's fixes.
    func clear() {
        try? FileManager.default.removeItem(at: directory)
    }
}
