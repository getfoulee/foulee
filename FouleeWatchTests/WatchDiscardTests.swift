import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// « Annuler la séance » (#1047): a session started by mistake leaves nothing.
@Suite("Watch discard")
struct WatchDiscardTests {
    @Test("A discarded session saves nothing, tells the iPhone it is over and goes home")
    func discards() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .running)
        stub.clock.advance(by: 20)
        #expect(store.canDiscard)

        await store.discard()

        #expect(stub.discardCalls == 1)
        #expect(stub.finishCalls == 0)
        #expect(stub.stampedDetails.isEmpty)
        #expect(stub.sentSnapshots.last?.isEnded == true)
        #expect(store.state == .idle)
    }

    @Test("Nothing to discard at home")
    func idle() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        #expect(store.canDiscard == false)
        await store.discard()
        #expect(stub.discardCalls == 0)
    }
}
