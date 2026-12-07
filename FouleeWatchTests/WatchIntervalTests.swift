import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// Custom intervals on the wrist (#880).
@Suite("Watch intervals")
struct WatchIntervalTests {
    private final class Preferences: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values[key] = nil }
    }

    private let circuit = IntervalPlan(work: .time(40), recovery: .time(20), repeats: 3)

    private func session(
        _ plan: IntervalPlan,
        preferences: Preferences = Preferences()
    ) async -> (WorkoutHealthKitStub, WatchWorkoutStore) {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.strengthPreferences = preferences
        await store.start(activity: .hiit)
        store.startIntervals(plan)
        return (stub, store)
    }

    private func status(_ store: WatchWorkoutStore) -> IntervalStatus? {
        guard case .active(let metrics) = store.state else { return nil }
        return metrics.intervals
    }

    @Test("A plan starts on its first effort, counted down")
    func starts() async throws {
        let (stub, store) = await session(circuit)
        let status = try #require(status(store))
        #expect(status.step?.kind == .work)
        #expect(status.step?.repetition == 1)
        #expect(status.repeats == 3)
        #expect(status.remaining == .time(40))
        #expect(status.endsAt == stub.clock.now.addingTimeInterval(40))
    }

    @Test("A timed step hands over to the next at its goal")
    func handsOver() async throws {
        let (stub, store) = await session(circuit)
        stub.clock.advance(by: 45)
        store.refreshIntervals()
        let status = try #require(status(store))
        #expect(status.step?.kind == .recovery)
        #expect(status.remaining == .time(15))
        #expect(status.effortsDone == 1)
    }

    @Test("A pause stops the step's clock")
    func pause() async throws {
        let (stub, store) = await session(circuit)
        stub.clock.advance(by: 10)
        store.pause()
        stub.clock.advance(by: 300)
        store.refreshIntervals()
        let status = try #require(status(store))
        #expect(status.step?.kind == .work)
        #expect(status.remaining == .time(30))
        #expect(status.endsAt == nil, "no countdown while paused")
    }

    @Test("« Suivant » ends an open step and marks it in the workout")
    func next() async throws {
        let plan = IntervalPlan(work: .open, recovery: .time(60), repeats: 2)
        let (stub, store) = await session(plan)
        let start = stub.clock.now
        stub.clock.advance(by: 95)
        #expect(try #require(status(store)).remaining == .open)

        await store.nextIntervalStep()
        #expect(stub.segments == [DateInterval(start: start, end: stub.clock.now)])
        #expect(try #require(status(store)).step?.kind == .recovery)
    }

    @Test("The plan ends, and the session carries on")
    func finishes() async throws {
        let plan = IntervalPlan(work: .open, recovery: nil, repeats: 1)
        let (_, store) = await session(plan)
        await store.nextIntervalStep()
        let status = try #require(status(store))
        #expect(status.step == nil)
        #expect(status.effortsDone == 1)
        guard case .active = store.state else {
            Issue.record("the session must go on")
            return
        }
    }

    @Test("A plan under way survives a relaunch, and a new session starts without it")
    func relaunch() async throws {
        let preferences = Preferences()
        let (stub, store) = await session(circuit, preferences: preferences)
        stub.clock.advance(by: 45)
        store.refreshIntervals()
        let saved = try #require(store.savedIntervalRun())
        #expect(saved.progress.currentStep?.kind == .recovery)

        let relaunched = WorkoutHealthKitStub()
        relaunched.recoverable = RecoverableSession(activity: .hiit, startedAt: relaunched.clock.now.addingTimeInterval(-45), elapsed: 45)
        let recovered = relaunched.makeStore()
        recovered.strengthPreferences = preferences
        await recovered.recover()
        #expect(try #require(status(recovered)).step?.kind == .recovery)

        store.reset()
        #expect(store.savedIntervalRun() == nil)
    }

    @Test("The steps done go to the iPhone when the session ends, the last one cut short")
    func sendsSteps() async throws {
        let (stub, store) = await session(circuit)
        let sent = Sent()
        store.sendDetail = { sent.details.append($0) }
        stub.clock.advance(by: 45)
        store.refreshIntervals()
        stub.clock.advance(by: 5)
        await store.stop()

        let steps = try #require(sent.details.first?.intervals)
        #expect(steps.map(\.kind) == [.work, .recovery])
        #expect(steps.first?.duration == 40)
        #expect(steps.last?.duration == 10)
        #expect(sent.details.first?.strength == nil)
    }
}
