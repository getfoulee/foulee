import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// The one way the watch starts a session (#1073).
@MainActor
@Suite("Watch start request")
struct WatchStartRequestTests {
    private static func activeMetrics(of store: WatchWorkoutStore) -> WatchWorkoutMetrics? {
        if case .active(let metrics) = store.state { metrics } else { nil }
    }

    @Test("A start is remembered once, with the store's clock")
    func recordsTheStart() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        var recorded: [(SessionActivity, Date)] = []
        store.recordsStart = { recorded.append(($0, $1)) }

        await store.start(.plain(.running))

        #expect(recorded.map(\.0) == [.running])
        #expect(recorded.map(\.1) == [stub.clock.now])
        #expect(stub.startCalls == 1)
    }

    @Test("A second tap while Santé is still asked starts nothing more")
    func aDoubleTapStartsOneSession() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }

        async let first: Void = store.start(.plain(.walking))
        async let second: Void = store.start(.plain(.walking))
        _ = await (first, second)

        #expect(stub.startCalls == 1)
    }

    @Test("A swim starts in the pool chosen")
    func aSwimStartsInItsPool() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.recordsStart = { _, _ in }

        await store.start(.swim(.poolSwimming, .standard))

        let metrics = try #require(Self.activeMetrics(of: store))
        #expect(metrics.pool == .standard)
    }
}
