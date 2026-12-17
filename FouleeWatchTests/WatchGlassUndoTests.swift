import FouleeDomain
import Foundation
import Testing
import UserNotifications
@testable import FouleeWatch

/// « J'ai bu » answers at the tap, and a glass is taken back in one tap
/// (#1327); a hydration reminder goes quiet during an outing.
@Suite("Watch glass undo")
struct WatchGlassUndoTests {
    /// An undo window that stays open until the test closes it.
    private final class Gate: Sendable {
        let stream: AsyncStream<Void>
        let continuation: AsyncStream<Void>.Continuation

        init() {
            (stream, continuation) = AsyncStream<Void>.makeStream()
        }

        func wait() async {
            for await _ in stream { return }
        }

        func open() {
            continuation.yield()
        }
    }

    private func settle(until landed: () -> Bool) async {
        for _ in 0..<1_000 where !landed() {
            await Task.yield()
        }
    }

    @Test("A logged glass offers « Annuler » for five seconds, then lets it go")
    func undoWindowCloses() async throws {
        let gate = Gate()
        let store = try WatchTodayStore.isolated(undoWindow: { _ in await gate.wait() })

        await store.logGlass()
        #expect(store.undoableGlassML == 250)
        #expect(store.glassWrite == nil)
        #expect(WatchTodayStore.undoDuration == .seconds(5))

        gate.open()
        await settle { store.undoableGlassML == nil }
        #expect(store.undoableGlassML == nil)
    }

    @Test("« Annuler » takes the glass back out of Santé and re-reads the water")
    func undoRemovesTheGlass() async throws {
        let fake = FakeWatchDayHealth()
        fake.water = 500
        let gate = Gate()
        let store = try WatchTodayStore.isolated(health: fake.health, undoWindow: { _ in await gate.wait() })
        await store.logGlass()
        try #require(store.undoableGlassML != nil)

        fake.water = 250
        await store.undoGlass()

        #expect(fake.removals == 1)
        #expect(store.undoableGlassML == nil)
        #expect(store.waterML == 250)
        #expect(store.hydrationError == nil)
        #expect(store.glassWrite == nil)
    }

    @Test("A glass Santé will not give back says what to do")
    func failedUndoSaysSo() async throws {
        let fake = FakeWatchDayHealth()
        fake.removes = false
        let gate = Gate()
        let store = try WatchTodayStore.isolated(health: fake.health, undoWindow: { _ in await gate.wait() })
        await store.logGlass()

        await store.undoGlass()

        #expect(store.hydrationError == "Verre non retiré — retire-le dans Santé")
    }

    @Test("Nothing to take back without a glass just logged")
    func undoWithoutGlassDoesNothing() async throws {
        let fake = FakeWatchDayHealth()
        fake.logOutcome = .failed
        let store = try WatchTodayStore.isolated(health: fake.health)

        await store.logGlass()
        await store.undoGlass()

        #expect(store.undoableGlassML == nil)
        #expect(fake.removals == 0)
    }

    @Test("A hydration reminder is a silent banner during an outing, and rings at rest")
    func reminderPresentation() {
        let category = HydrationNotification.category
        #expect(WatchHydrationNotificationCenter.presentation(category: category, duringOuting: true) == [.banner])
        #expect(WatchHydrationNotificationCenter.presentation(category: category, duringOuting: false) == [.banner, .sound])
        #expect(WatchHydrationNotificationCenter.presentation(category: "other", duringOuting: true) == [.banner, .sound])
    }
}
