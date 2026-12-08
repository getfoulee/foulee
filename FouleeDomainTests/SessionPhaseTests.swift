import Testing
@testable import FouleeDomain

@Suite("SessionPhase")
struct SessionPhaseTests {
    @Test("Each change of a session is named once, the same on every device")
    func changes() {
        #expect(SessionPhase.running.change(from: .idle) == .start)
        #expect(SessionPhase.paused.change(from: .running) == .pause)
        #expect(SessionPhase.running.change(from: .paused) == .resume)
        #expect(SessionPhase.ended.change(from: .running) == .end)
        #expect(SessionPhase.ended.change(from: .paused) == .end)
        #expect(SessionPhase.idle.change(from: .ended) == nil)
        #expect(SessionPhase.running.change(from: .running) == nil)
    }
}
