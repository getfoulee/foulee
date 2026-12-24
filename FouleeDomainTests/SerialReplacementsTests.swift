import Foundation
import os
import Testing
@testable import FouleeDomain

/// Pending requests replaced one set at a time, and only when their inputs
/// changed (#1585).
@Suite("Serial replacements")
struct SerialReplacementsTests {
    private struct Refused: Error {}

    private let applied = OSAllocatedUnfairLock(initialState: [String]())

    private func replace(
        _ inputs: Int,
        key: String = "water",
        in replacements: SerialReplacements<String, Int>
    ) async -> Bool {
        await replacements.replace(key, from: { inputs }, with: { [applied] value in
            applied.withLock { $0.append("\(key) \(value)") }
        })
    }

    @Test("The same inputs replace once, new inputs again")
    func onlyWhenChanged() async {
        let replacements = SerialReplacements<String, Int>()
        #expect(await replace(1, in: replacements))
        #expect(await replace(1, in: replacements))
        #expect(await replace(2, in: replacements))
        #expect(await replace(1, in: replacements))
        #expect(applied.withLock { $0 } == ["water 1", "water 2", "water 1"])
    }

    @Test("Each set has its own inputs")
    func perKey() async {
        let replacements = SerialReplacements<String, Int>()
        _ = await replace(1, in: replacements)
        _ = await replace(1, key: "outing", in: replacements)
        _ = await replace(1, in: replacements)
        #expect(applied.withLock { $0 } == ["water 1", "outing 1"])
    }

    @Test("A replacement that failed runs again with the same inputs")
    func failureIsRetried() async {
        let replacements = SerialReplacements<String, Int>()
        let failed = await replacements.replace("water", from: { 1 }, with: { _ in throw Refused() })
        #expect(!failed)
        #expect(await replace(1, in: replacements))
        #expect(applied.withLock { $0 } == ["water 1"])
    }

    @Test("A partial change makes the next replacement run")
    func changeForgets() async {
        let replacements = SerialReplacements<String, Int>()
        _ = await replace(1, in: replacements)
        #expect(await replacements.change("water") {})
        #expect(await replacements.change("water") { throw Refused() } == false)
        _ = await replace(1, in: replacements)
        #expect(applied.withLock { $0 } == ["water 1", "water 1"])
    }

    /// The sync at the return to the foreground and the grid shifted after a
    /// glass: the second waits for the first, and reads its inputs only then.
    @Test("Replacements run one at a time, in the order asked, each reading its inputs in its turn")
    func oneAtATime() async {
        let replacements = SerialReplacements<String, Int>()
        let log = OSAllocatedUnfairLock(initialState: [String]())
        let gate = OSAllocatedUnfairLock<CheckedContinuation<Void, Never>?>(initialState: nil)

        async let first = replacements.replace("water", from: { 1 }, with: { _ in
            log.withLock { $0.append("first starts") }
            await withCheckedContinuation { continuation in gate.withLock { $0 = continuation } }
            log.withLock { $0.append("first ends") }
        })
        while gate.withLock({ $0 == nil }) { await Task.yield() }
        async let second = replacements.replace("water", from: {
            log.withLock { $0.append("second reads") }
            return 2
        }, with: { _ in log.withLock { $0.append("second runs") } })
        // The second is asked for while the first is held.
        for _ in 0..<100 { await Task.yield() }
        #expect(log.withLock { $0 } == ["first starts"])

        gate.withLock { $0 }?.resume()
        _ = await (first, second)
        #expect(log.withLock { $0 } == ["first starts", "first ends", "second reads", "second runs"])
    }
}
