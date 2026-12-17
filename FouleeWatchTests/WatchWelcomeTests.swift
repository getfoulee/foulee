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
    func once() async {
        let defaults = cleanDefaults()
        #expect(await WatchWelcome.isNeeded(defaults: defaults, askHealth: { false }))
        WatchWelcome.markSeen(defaults: defaults)
        #expect(!(await WatchWelcome.isNeeded(defaults: defaults, askHealth: { false })))
    }

    @Test("An install that already answered Santé is not greeted")
    func existingInstall() async {
        #expect(!(await WatchWelcome.isNeeded(defaults: cleanDefaults(), askHealth: { true })))
    }

    /// The freeze of #1356: Santé was asked at every launch, welcome seen or not.
    @Test("A welcome already seen never asks Santé")
    func seenSkipsHealth() async {
        let defaults = cleanDefaults()
        WatchWelcome.markSeen(defaults: defaults)
        var asked = 0
        let needed = await WatchWelcome.isNeeded(defaults: defaults, askHealth: {
            asked += 1
            return false
        })
        #expect(!needed)
        #expect(asked == 0)
        #expect(WatchWelcome.known(defaults: defaults) == false)
    }

    @Test("A new install leaves the decision to Santé")
    func newInstallUndecided() {
        #expect(WatchWelcome.known(defaults: cleanDefaults()) == nil)
    }
}
