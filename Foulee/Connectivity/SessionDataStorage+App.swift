import FouleeDomain
import Foundation

nonisolated extension SessionDataStorage {
    /// The app's own: `Application Support/SessionData/`, and the standard
    /// defaults the values lived in up to v1.74.1. No other process reads
    /// them, so nothing here is in the App Group.
    static var app: SessionDataStorage {
        SessionDataStorage(
            legacy: UserDefaults.standard,
            directory: URL.applicationSupportDirectory.appending(path: "SessionData", directoryHint: .isDirectory)
        )
    }
}
