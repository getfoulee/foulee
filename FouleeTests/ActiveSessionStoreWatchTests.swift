import Clocks
import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The phone's session, shown and steered from the wrist (issue #342): the
/// phone stays the only recorder and tells the wrist where it stands.
@Suite("ActiveSessionStore on the wrist")
struct ActiveSessionStoreWatchTests {
    private let frozen = Date(timeIntervalSince1970: 1_700_000_000)

    private func withStore(
        now: LockedRef<Date>? = nil,
        retold: LockedRef<[SessionSnapshot]> = LockedRef([]),
        listening: Bool = true,
        _ body: (ActiveSessionStore, LockedRef<[SessionSnapshot?]>) async throws -> Void
    ) async throws {
        let told = LockedRef<[SessionSnapshot?]>([])
        let frozen = frozen
        try await withDependencies {
            $0.date = DateGenerator { now?.value ?? frozen }
            $0.pedometer = .testValue
            $0.healthWorkouts = .testValue
            $0.continuousClock = TestClock()
            $0.watchLive = WatchLiveClient(
                publish: { told.set(told.value + [$0]) },
                retell: { retold.set(retold.value + [$0]) },
                isListening: { listening }
            )
        } operation: {
            try await body(ActiveSessionStore(), told)
        }
    }

    // MARK: - What the wrist is told

    @Test("Every change of phase is told at once")
    func phasesAreTold() async throws {
        try await withStore { store, told in
            store.start(activity: .running)
            await store.pause()
            store.resume()
            await store.stop()

            #expect(told.value.map { $0?.phase } == [.active, .paused, .active, .ended])
            #expect(told.value.first??.activity == .running)
            #expect(told.value.first??.sentAt == frozen)
        }
    }

    /// The wrist hides it on « ended » already; « no session » is what lets the
    /// context forget it.
    @Test("A session put away is withdrawn")
    func resetWithdraws() async throws {
        try await withStore { store, told in
            store.start()
            await store.stop()
            store.reset()
            #expect(told.value.last == .some(nil))
            #expect(ActiveSessionStore.current !== store)
        }
    }

    /// Ticks come every second; the wrist needs news every few.
    @Test("A session in flight is retold only once the interval has passed")
    func retellingIsPaced() async throws {
        try await withStore { store, told in
            store.start()
            await store.tellWatchIfDue()
            #expect(told.value.count == 1)
        }
    }

    /// The phase is unchanged: the context is left alone, so the wrist
    /// rewrites and reloads nothing (#1039).
    @Test("A session in flight is retold live only, the context left as it is")
    func retellingIsLiveOnly() async throws {
        let now = LockedRef(frozen)
        let retold = LockedRef<[SessionSnapshot]>([])
        try await withStore(now: now, retold: retold) { store, told in
            store.start()
            now.set(frozen.addingTimeInterval(ActiveSessionStore.watchInterval))
            await store.tellWatchIfDue()
            await store.tellWatchIfDue()
            #expect(told.value.count == 1)
            #expect(retold.value.count == 1)
            #expect(retold.value.first?.sentAt == now.value)
        }
    }

    /// No Apple Watch, or Foulée closed on it (#1480): the route is not
    /// thinned nor the snapshot built every few seconds for nobody.
    @Test("Nothing is retold to a wrist that does not listen")
    func nothingForAnAbsentWrist() async throws {
        let now = LockedRef(frozen)
        let retold = LockedRef<[SessionSnapshot]>([])
        try await withStore(now: now, retold: retold, listening: false) { store, told in
            store.start()
            now.set(frozen.addingTimeInterval(ActiveSessionStore.watchInterval))
            await store.tellWatchIfDue()
            #expect(retold.value.isEmpty)
            // A change of phase still goes to the context, for later.
            #expect(told.value.count == 1)
        }
    }

    @Test("The figures are the session's own")
    func figures() async throws {
        try await withStore { store, _ in
            store.start(activity: .running)
            await store.pause()
            let snapshot = try #require(store.watchSnapshot(at: frozen))
            #expect(snapshot.phase == .paused)
            #expect(snapshot.timerBasis == nil)
            #expect(snapshot.steps == 0)
            #expect(snapshot.route.allSatisfy { $0.activity == .running })
        }
    }

    @Test("Nothing to tell without a session")
    func idleIsNothing() async throws {
        try await withStore { store, told in
            #expect(store.watchSnapshot(at: frozen) == nil)
            store.reset()
            #expect(told.value.isEmpty)
        }
    }

    // MARK: - Commands from the wrist

    @Test("The wrist can pause, resume and stop the session")
    func commandsAreCarriedOut() async throws {
        try await withStore { store, _ in
            store.start()
            #expect(ActiveSessionStore.current === store)

            #expect(await store.perform(.pause))
            _ = try #require(store.state.pausedSession)

            #expect(await store.perform(.resume))
            _ = try #require(store.state.activeSession)

            #expect(await store.perform(.stop))
            _ = try #require(store.state.finishedSession)
        }
    }

    /// The tap and the phone's own button can cross: the late one must not
    /// pretend it did something.
    @Test("A command the session is not in a state to obey is refused")
    func staleCommandsAreRefused() async throws {
        try await withStore { store, _ in
            #expect(await store.perform(.stop) == false)
            store.start()
            #expect(await store.perform(.resume) == false)
            await store.stop()
            #expect(await store.perform(.pause) == false)
        }
    }
}
