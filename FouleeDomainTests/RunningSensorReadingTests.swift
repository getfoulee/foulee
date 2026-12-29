import FouleeDomain
import Foundation
import Testing

/// A foot pod's Bluetooth messages (#1223), as the standard lays them out.
@Suite("Running sensor reading")
struct RunningSensorReadingTests {
    private static let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func movement(_ speed: Double, _ count: UInt8, flags: UInt8 = 0) -> Data {
        let raw = UInt16(speed * 256)
        return Data([flags, UInt8(raw & 0xFF), UInt8(raw >> 8), count])
    }

    @Test("The speed gives the pace, and optional fields after it change nothing")
    func speedAndPace() throws {
        var reading = RunningSensorReading()
        reading.take(movement: movement(3, 160, flags: 0b11) + Data([0x6E, 0, 1, 2, 3, 4]), at: Self.now)
        #expect(reading.metersPerSecond == 3)
        #expect(abs(try #require(reading.pace) - 333.3) < 0.1)
    }

    @Test("One foot or both, the cadence is the steps of both", arguments: [
        (3.0, UInt8(82), 164.0), (3.0, 164, 164), (1.4, 55, 110), (1.4, 110, 110), (5.0, 92, 184), (5.0, 184, 184), (0, 0, 0)
    ])
    func cadenceOfBothFeet(speed: Double, count: UInt8, steps: Double) throws {
        var reading = RunningSensorReading()
        reading.take(movement: movement(speed, count), at: Self.now)
        #expect(abs(try #require(reading.stepsPerSecond) * 60 - steps) < 0.001)
    }

    @Test("Standing still has no pace")
    func standingStill() {
        var reading = RunningSensorReading()
        reading.take(movement: movement(0, 0), at: Self.now)
        #expect(reading.pace == nil)
    }

    @Test("A message cut short or out of reach changes nothing")
    func refused() {
        var reading = RunningSensorReading()
        reading.take(movement: Data(), at: Self.now)
        reading.take(movement: Data([0, 0, 3]), at: Self.now)
        reading.take(movement: Data([0, 0xFF, 0xFF, 90]), at: Self.now)
        reading.take(power: Data([0, 0, 1]), at: Self.now)
        reading.take(power: Data([0, 0, 0xFF, 0xFF]), at: Self.now)
        reading.take(power: Data([0, 0, 0xFF, 0x7F]), at: Self.now)
        #expect(reading == RunningSensorReading())
    }

    /// `Data` cut from a longer one keeps its indices: read by position.
    @Test("The power is read, from a slice too")
    func power() {
        var reading = RunningSensorReading()
        reading.take(power: Data([9, 9, 0, 0, 0xFA, 0]).dropFirst(2), at: Self.now)
        #expect(reading.watts == 250)
    }

    @Test("Each figure goes with the age of its own message")
    func freshness() {
        var reading = RunningSensorReading()
        reading.take(movement: movement(3, 80), at: Self.now)
        let later = Self.now.addingTimeInterval(RunningSensorReading.maximumAge)
        reading.take(power: Data([0, 0, 0xFA, 0]), at: later)
        #expect(reading.fresh(at: later) == reading)
        let after = reading.fresh(at: later.addingTimeInterval(1))
        #expect(after.pace == nil)
        #expect(after.stepsPerSecond == nil)
        #expect(after.watts == 250)
    }
}
