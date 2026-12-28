import FouleeDomain
import Foundation

/// The watch's route journal: whole locations, in the app's own container.
typealias LocationJournal = RouteJournal<LocationFix>

nonisolated extension RouteJournal where Fix == LocationFix {
    static var live: LocationJournal {
        LocationJournal(directory: URL.applicationSupportDirectory.appending(path: "RouteJournal", directoryHint: .isDirectory))
    }
}
