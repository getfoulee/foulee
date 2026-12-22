import FouleeDomain
import Testing
@testable import Foulee

/// « Quel sport ? » answers its first touch only (#1414): the sheet stays
/// tappable while it slides away, and a second tap must not start twice.
@Suite("Sport picker latch")
struct SportPickerLatchTests {
    @Test("A quick double tap on a start button makes one request")
    func doubleTapStartsOnce() throws {
        var latch = SportPickerLatch()
        var requests: [SportPickerAction] = []
        let tap = SportPickerAction.start(.cycling, onWatch: false)
        for _ in 0..<2 {
            guard latch.claim(tap) else { continue }
            requests.append(tap)
        }
        #expect(requests == [.start(.cycling, onWatch: false)])
        let action = try #require(latch.action)
        #expect(action == .start(.cycling, onWatch: false))
    }

    @Test("After a start, choosing another row or closing changes nothing")
    func startWinsOverLaterTouches() {
        var latch = SportPickerLatch()
        #expect(claim(.start(.running, onWatch: true), in: &latch))
        #expect(claim(.choose(.yoga), in: &latch) == false)
        #expect(claim(.start(.yoga, onWatch: true), in: &latch) == false)
        #expect(claim(.close, in: &latch) == false)
        #expect(latch.action == .start(.running, onWatch: true))
    }

    @Test("Choosing a row selects only, and a start right after is ignored")
    func chooseThenStart() {
        var latch = SportPickerLatch()
        #expect(claim(.choose(.cycling), in: &latch))
        #expect(claim(.start(.cycling, onWatch: false), in: &latch) == false)
        #expect(latch.action == .choose(.cycling))
    }

    @Test("Closing first cancels: a start tapped while the sheet slides away is ignored")
    func closeCancels() {
        var latch = SportPickerLatch()
        #expect(claim(.close, in: &latch))
        #expect(claim(.start(.walking, onWatch: false), in: &latch) == false)
        #expect(latch.action == .close)
    }

    /// `#expect` cannot call a mutating method itself.
    private func claim(_ action: SportPickerAction, in latch: inout SportPickerLatch) -> Bool {
        latch.claim(action)
    }
}
