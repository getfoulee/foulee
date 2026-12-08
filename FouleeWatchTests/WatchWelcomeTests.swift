import Foundation
import Testing
@testable import FouleeWatch

/// The watch's first launch greets before Santé asks (#926).
@Suite("Watch welcome")
struct WatchWelcomeTests {
    private func cleanDefaults() -> UserDefaults {
        let name = "WatchWelcomeTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("Shown once on a new install, never after")
    func once() {
        let defaults = cleanDefaults()
        #expect(WatchWelcome.isNeeded(defaults: defaults, healthAnswered: false))
        WatchWelcome.markSeen(defaults: defaults)
        #expect(!WatchWelcome.isNeeded(defaults: defaults, healthAnswered: false))
    }

    @Test("An install that already answered Santé is not greeted")
    func existingInstall() {
        #expect(!WatchWelcome.isNeeded(defaults: cleanDefaults(), healthAnswered: true))
    }
}
