import FouleeDomain
import Foundation
import Testing

@Suite("JSON in UserDefaults")
struct SettingsKeyValueStoreJSONTests {
    /// What a store keeps, as JSON: a day's figures by name.
    private typealias Stamp = [String: Double]

    private func freshDefaults() throws -> UserDefaults {
        let name = "SettingsKeyValueStoreJSONTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("A value written reads back the same")
    func roundTrip() throws {
        let defaults = try freshDefaults()
        let stamp: Stamp = ["steps": 4_218, "km": 4.2]
        defaults.setEncoded(stamp, forKey: "stamp")
        #expect(defaults.decoded(Stamp.self, forKey: "stamp") == stamp)
    }

    @Test("A missing key and an unreadable value both read as nothing")
    func missingOrUnreadable() throws {
        let defaults = try freshDefaults()
        #expect(defaults.decoded(Stamp.self, forKey: "absent") == nil)
        defaults.set(Data("not json".utf8), forKey: "broken")
        #expect(defaults.decoded(Stamp.self, forKey: "broken") == nil)
    }

    @Test("What a plain JSONEncoder stored before still reads")
    func readsWhatWasStored() throws {
        let defaults = try freshDefaults()
        let stamp: Stamp = ["minutes": 7]
        defaults.set(try JSONEncoder().encode(stamp), forKey: "legacy")
        #expect(defaults.decoded(Stamp.self, forKey: "legacy") == stamp)
    }

    @Test("Nothing to keep removes the key")
    func nilRemoves() throws {
        let defaults = try freshDefaults()
        defaults.setEncoded(["sets": 1], forKey: "plan")
        defaults.setEncoded(Stamp?.none, forKey: "plan")
        #expect(defaults.object(forKey: "plan") == nil)
    }
}
