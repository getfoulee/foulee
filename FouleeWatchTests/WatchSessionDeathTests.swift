import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// A session that dies by itself is closed like one the wearer stops
/// (#1575): same books, and an end that « Réessayer » does not move.
@Suite("Watch session death")
struct WatchSessionDeathTests {
    /// A strength session with one set done and a second under way, dead
    /// 100 s after its start.
    private func deadStrengthSession(telling sent: Sent = Sent()) async -> (WorkoutHealthKitStub, WatchWorkoutStore) {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.strength.preferences = WatchStrengthTests.Preferences()
        store.sendDetail = { sent.details.append($0) }
        await store.start(activity: .strength)
        store.startSet()
        stub.clock.advance(by: 45)
        await store.finishSet()
        stub.clock.advance(by: 30)
        store.startSet()
        stub.clock.advance(by: 25)
        store.handleSessionFailure("séance interrompue")
        return (stub, store)
    }

    @Test("« Réessayer » 20 minutes after the session died saves it ending at its death")
    func retryKeepsTheEndOfTheFailure() async throws {
        let (stub, store) = await deadStrengthSession()
        let death = stub.clock.now
        stub.clock.advance(by: 20 * 60)

        await store.retrySave()

        #expect(stub.endCollectionDates == [death])
        #expect(stub.finishCalls == 1)
        let ended = try #require(store.state.ended)
        #expect(ended.saveFailed == false)
        #expect(ended.metrics.elapsed == 100)
    }

    @Test("The sets of a session that died go to the iPhone at once, the set under way among them")
    func deathSendsTheSets() async throws {
        let sent = Sent()
        let (stub, store) = await deadStrengthSession(telling: sent)

        let detail = try #require(sent.details.first)
        #expect(sent.details.count == 1)
        #expect(detail.strength?.sets.count == 2)
        #expect(detail.strength?.sets.last?.end == stub.clock.now)
        #expect(try #require(store.state.ended).metrics.strength?.sets == 2)
    }

    @Test("The summary of a session that died has its legs and a clock that stands still")
    func deathClosesTheSummary() async throws {
        let (stub, store) = await deadStrengthSession()

        let ended = try #require(store.state.ended)
        #expect(ended.saveFailed == true)
        #expect(ended.metrics.timerBasis == nil)
        #expect(ended.metrics.elapsed == 100)
        #expect(ended.metrics.legs.map(\.end) == [stub.clock.now])
    }

    @Test("The retry writes the last set and the detail on the workout, once")
    func retryStampsTheWorkout() async throws {
        let sent = Sent()
        let (stub, store) = await deadStrengthSession(telling: sent)
        let death = stub.clock.now
        stub.finishError = StubError()
        stub.clock.advance(by: 60)
        await store.retrySave()
        stub.finishError = nil
        stub.clock.advance(by: 60)

        await store.retrySave()

        #expect(try #require(store.state.ended).saveFailed == false)
        #expect(stub.segments.count == 2)
        #expect(stub.segments.last?.end == death)
        #expect(stub.stampedDetails == sent.details)
        #expect(sent.details.count == 1)
        #expect(stub.endCollectionDates == [death])
    }

    @Test("A stop whose collection would not end is retried with the end of the stop")
    func retryAfterFailedStopKeepsItsEnd() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        stub.clock.advance(by: 600)
        let stopped = stub.clock.now
        stub.endCollectionError = StubError()
        await store.stop()
        stub.endCollectionError = nil
        stub.clock.advance(by: 20 * 60)

        await store.retrySave()

        #expect(stub.endCollectionDates == [stopped])
        #expect(store.state.ended?.saveFailed == false)
    }
}
