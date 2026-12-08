import Foundation
import Testing
@testable import Foulee

/// Notifications are asked for after the first session, not before (#757).
@Suite("Notification prompt gate")
struct NotificationPromptGateTests {
    private func cleanDefaults() -> UserDefaults {
        let name = "NotificationPromptGateTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("Closed on a new install, opened by the first session recorded here")
    func opensOnTheFirstSession() {
        let defaults = cleanDefaults()
        #expect(!NotificationPromptGate.isOpen(defaults))
        SessionNotifier.recordedHere(from: .distantPast, to: .distantPast.addingTimeInterval(600), defaults: defaults)
        #expect(NotificationPromptGate.isOpen(defaults))
    }
}
