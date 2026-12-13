import Foundation
import Testing
@testable import FouleeDomain

/// « Démarrer » on the watch face (#1050).
@Suite("Watch start link")
struct WatchStartLinkTests {
    @Test("Only the start link starts a session")
    func onlyStart() throws {
        #expect(WatchStartLink.isStart(WatchStartLink.url))
        #expect(WatchStartLink.isStart(try #require(URL(string: "foulee://start?sport=running"))) == false)
        #expect(WatchStartLink.isStart(try #require(URL(string: "foulee://hydration"))) == false)
    }

    @Test("The face names the sport the app's « Démarrer » starts")
    func syncedChoice() throws {
        let suiteName = "watch-start-link-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        #expect(SportChoice.synced(from: defaults).activity == .walking)
        LastSportPreference.write(LastSport(.running, at: Date(timeIntervalSince1970: 1_800_000_000)), to: defaults)
        #expect(SportChoice.synced(from: defaults).activity == .running)
    }
}
