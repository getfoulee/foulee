import Foundation
import Testing
@testable import FouleeDomain

/// The « Masquer les chiffres » switch as the widgets read it (#717).
@Suite("Lock Screen privacy")
struct LockScreenPrivacyTests {
    private func freshDefaults() throws -> UserDefaults {
        let suite = "LockScreenPrivacyTests-\(UUID().uuidString)"
        return try #require(UserDefaults(suiteName: suite))
    }

    @Test("Never set, the figures are shown as before")
    func offByDefault() throws {
        #expect(LockScreenPrivacy.hidesFigures(in: try freshDefaults()) == false)
    }

    @Test("Without a store, the figures are shown")
    func offWithoutAStore() {
        #expect(LockScreenPrivacy.hidesFigures(in: nil) == false)
    }

    @Test("The switch reads back as written")
    func roundTrip() throws {
        let defaults = try freshDefaults()
        LockScreenPrivacy.write(true, to: defaults)
        #expect(LockScreenPrivacy.hidesFigures(in: defaults))
        LockScreenPrivacy.write(false, to: defaults)
        #expect(LockScreenPrivacy.hidesFigures(in: defaults) == false)
    }
}
