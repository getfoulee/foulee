import Foundation
import Testing
@testable import FouleeDomain

@Suite("FluidityInterval")
struct FluidityIntervalTests {
    @Test("An interval reports its duration once, then nothing")
    func endsOnce() throws {
        let start = ContinuousClock.now
        let interval = FluidityInterval("Test", start: start)

        let elapsed = try #require(interval.end(at: start + .milliseconds(1_250)))

        #expect(elapsed == .milliseconds(1_250))
        #expect(interval.end(at: start + .seconds(5)) == nil)
    }
}
