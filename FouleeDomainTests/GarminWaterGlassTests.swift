import Foundation
import Testing
@testable import FouleeDomain

/// The keys below are the contract with
/// `source/WaterMessage.mc` in getfoulee/garmin.
@Suite("Garmin water glass")
struct GarminWaterGlassTests {
    /// The phone's clock: shortly after the message's dates.
    private static let now = Date(timeIntervalSince1970: 1_760_970_000)

    private static func decode(_ message: Any) -> GarminWaterGlass? {
        GarminWaterGlass.decode(message, now: now)
    }

    private static func message(_ overrides: [String: Any] = [:]) -> [String: Any] {
        [
            "t": "water",
            "v": 1,
            "id": "1760961600-42",
            "at": 1_760_961_600,
            "ml": 250,
        ].merging(overrides) { _, new in new }
    }

    @Test("The glass is read whole, and known to Santé by its id")
    func fullMessage() throws {
        let glass = try #require(Self.decode(Self.message()))
        #expect(glass.id == "1760961600-42")
        #expect(glass.loggedAt == Date(timeIntervalSince1970: 1_760_961_600))
        #expect(glass.milliliters == 250)
        #expect(glass.syncIdentifier == "garmin.water.1760961600-42")
    }

    @Test("Another type, another version, or no id, date or volume is refused whole")
    func refused() {
        #expect(Self.decode(Self.message(["t": "summary"])) == nil)
        #expect(Self.decode(Self.message(["v": 2])) == nil)
        #expect(Self.decode(Self.message(["id": ""])) == nil)
        #expect(Self.decode(Self.message(["id": 42])) == nil)
        #expect(Self.decode(Self.message(["at": 0])) == nil)
        #expect(Self.decode(Self.message(["ml": 0])) == nil)
        #expect(Self.decode(Self.message(["ml": "250"])) == nil)
        #expect(Self.decode("water") == nil)
    }

    @Test("A volume past any serving is a bug, not a drink")
    func implausibleVolume() {
        #expect(Self.decode(Self.message(["ml": 2_000])) != nil)
        #expect(Self.decode(Self.message(["ml": 2_001])) == nil)
    }

    @Test("The same glass delivered twice waits once")
    func adding() {
        let glass = GarminWaterGlass(id: "a", loggedAt: Self.now, milliliters: 250)
        let other = GarminWaterGlass(id: "b", loggedAt: Self.now, milliliters: 250)
        let pending = GarminWaterGlass.adding(other, to: GarminWaterGlass.adding(glass, to: []))
        #expect(GarminWaterGlass.adding(glass, to: pending) == [glass, other])
    }

    @Test("A glass from the future or older than a week is refused")
    func dateOutOfBounds() {
        let now = Self.now.timeIntervalSince1970
        #expect(Self.decode(Self.message(["at": now + ConnectIQField.clockSkew])) != nil)
        #expect(Self.decode(Self.message(["at": now + ConnectIQField.clockSkew + 1])) == nil)
        #expect(Self.decode(Self.message(["at": now - GarminWaterGlass.maximumAge])) != nil)
        #expect(Self.decode(Self.message(["at": now - GarminWaterGlass.maximumAge - 1])) == nil)
        #expect(Self.decode(Self.message(["at": 1e300])) == nil)
    }

    @Test("An id longer than any the watch makes is refused")
    func overlongID() {
        let longest = String(repeating: "7", count: GarminWaterGlass.maximumIDLength)
        #expect(Self.decode(Self.message(["id": longest])) != nil)
        #expect(Self.decode(Self.message(["id": longest + "7"])) == nil)
    }
}
