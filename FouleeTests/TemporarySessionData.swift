import FouleeDomain
import Foundation
import Testing

/// A throwaway place for the session data: defaults standing for those of
/// v1.74.1 and a folder for the files, both removed after `body`.
func withSessionData(_ body: (SessionDataStorage, UserDefaults) async throws -> Void) async throws {
    let name = "SessionDataTests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    let directory = FileManager.default.temporaryDirectory.appending(path: name)
    defer {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: directory)
    }
    try await body(SessionDataStorage(legacy: defaults, directory: directory), defaults)
}
