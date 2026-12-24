import Foundation
import os
import Testing
@testable import FouleeDomain

/// Wakes that arrive together are served by one pass at a time (#1585).
@Suite("Merged passes")
struct MergedPassesTests {
    /// A wait that never returns, with no clock behind it.
    private static let never: @Sendable () async -> Void = {
        let silence = AsyncStream<Never> { _ in }
        for await _ in silence {}
    }

    /// The passes run, each held until the test lets it go.
    private final class Passes: Sendable {
        private let state = OSAllocatedUnfairLock(initialState: (
            ran: [HealthWake](),
            cancelled: 0,
            gates: [CheckedContinuation<Void, Never>]()
        ))

        var ran: [HealthWake] { state.withLock { $0.ran } }
        var cancelled: Int { state.withLock { $0.cancelled } }

        /// A pass that waits to be let go.
        func hold(_ kinds: HealthWake) async {
            await withCheckedContinuation { gate in
                state.withLock {
                    $0.ran.append(kinds)
                    $0.gates.append(gate)
                }
            }
            if Task.isCancelled { state.withLock { $0.cancelled += 1 } }
        }

        /// Let the oldest pass still held go, once it has started.
        func release() async {
            while true {
                let gate = state.withLock { $0.gates.isEmpty ? nil : $0.gates.removeFirst() }
                if let gate { return gate.resume() }
                await Task.yield()
            }
        }

        func started(_ count: Int) async {
            while ran.count < count { await Task.yield() }
        }
    }

    private func waiting(_ count: Int, on passes: MergedPasses<HealthWake>) async {
        while await passes.waiting != count { await Task.yield() }
    }

    @Test("A wake runs one pass over its kinds, and returns when it is over")
    func oneWake() async {
        let ran = OSAllocatedUnfairLock(initialState: [HealthWake]())
        let passes = MergedPasses<HealthWake>(expiringAfter: Self.never) { kinds in
            ran.withLock { $0.append(kinds) }
        }
        await passes.wake(kinds: .water)
        #expect(ran.withLock { $0 } == [.water])
    }

    @Test("Wakes that arrive during a pass are merged into the one that follows")
    func wakesDuringAPassAreMerged() async {
        let held = Passes()
        let passes = MergedPasses<HealthWake>(expiringAfter: Self.never) { await held.hold($0) }

        async let first: Void = passes.wake(kinds: .steps)
        await held.started(1)
        async let second: Void = passes.wake(kinds: .water)
        async let third: Void = passes.wake(kinds: .workouts)
        await waiting(3, on: passes)

        // One pass in flight: the two others have not started.
        #expect(held.ran == [.steps])
        await held.release()
        await first
        await held.started(2)
        #expect(held.ran == [.steps, [.water, .workouts]])
        await held.release()
        _ = await (second, third)
        #expect(held.ran.count == 2)
    }

    @Test("A pass that outlives its deadline is cancelled, and its callers return")
    func deadline() async {
        let held = Passes()
        let passes = MergedPasses<HealthWake>(expiringAfter: {}, pass: { await held.hold($0) })

        await passes.wake(kinds: .workouts)
        await held.started(1)
        #expect(held.ran == [.workouts])
        // The pass given up on sees its cancellation once the system answers.
        await held.release()
        while held.cancelled == 0 { await Task.yield() }

        // The next wake starts a new pass.
        await passes.wake(kinds: .steps)
        await held.started(2)
        #expect(held.ran == [.workouts, .steps])
        await held.release()
    }

    @Test("A caller that is cancelled returns at once, the pass goes on")
    func cancelledCaller() async {
        let held = Passes()
        let passes = MergedPasses<HealthWake>(expiringAfter: Self.never) { await held.hold($0) }

        let caller = Task { await passes.wake(kinds: .refresh) }
        await held.started(1)
        caller.cancel()
        await caller.value
        #expect(held.cancelled == 0)
        await held.release()
    }
}
