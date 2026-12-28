import CoreLocation
import FouleeDomain
import Foundation
import FouleeHealth
import Testing
@testable import FouleeWatch

/// Scriptable stand-in for `RouteRecorder` (issue #312): answers the
/// authorization question as told, and hands out a stream the test feeds.
final class FakeRouteSource {
    var granted = true
    private(set) var authorizationRequests = 0
    private(set) var openedStreams = 0
    private(set) var terminatedStreams = 0
    /// Every pause and resume asked of the GPS, in order.
    private(set) var pauses: [Bool] = []
    private var continuation: AsyncStream<CLLocation>.Continuation?

    var source: WatchRouteSource {
        WatchRouteSource(
            requestAuthorization: {
                self.authorizationRequests += 1
                return self.granted
            },
            updates: {
                AsyncStream { continuation in
                    continuation.onTermination = { _ in
                        Task { @MainActor in self.terminatedStreams += 1 }
                    }
                    Task { @MainActor in
                        self.continuation = continuation
                        self.openedStreams += 1
                    }
                }
            },
            setPaused: { self.pauses.append($0) }
        )
    }

    func deliver(latitude: Double, longitude: Double) {
        continuation?.yield(CLLocation(latitude: latitude, longitude: longitude))
    }

    func deliver(_ fix: CLLocation) {
        continuation?.yield(fix)
    }
}

extension WatchRouteSource {
    /// No GPS and no prompt: for suites that are not about the route. Without
    /// it they would reach the real `RouteRecorder` and raise a location sheet
    /// on the test host.
    static let inert = WatchRouteSource(
        requestAuthorization: { false },
        updates: { AsyncStream { $0.finish() } }
    )
}

@Suite("Watch route store")
struct WatchRouteStoreTests {
    @Test("Fixes are drawn in the order they arrive")
    func recordsFixes() async {
        let fake = FakeRouteSource()
        let store = WatchRouteStore(source: fake.source)
        store.start(outing: UUID())
        await waitUntil { fake.openedStreams == 1 }

        fake.deliver(latitude: 48.8634, longitude: 2.3270)
        fake.deliver(latitude: 48.8638, longitude: 2.3285)

        await waitUntil { store.locations.count == 2 }
        #expect(store.locations.first?.coordinate.latitude == 48.8634)
        #expect(store.locations.last?.coordinate.longitude == 2.3285)
        #expect(store.isDenied == false)
    }

    /// A fix arrives every second, and the page was drawn again for each
    /// of them whatever page was up.
    @Test("The route drawn follows the fixes only while « Plan » is on screen")
    func drawnOnlyWhileShown() async {
        let fake = FakeRouteSource()
        let store = WatchRouteStore(source: fake.source)
        store.start(outing: UUID())
        await waitUntil { fake.openedStreams == 1 }

        // Off screen: the first line, so the page is not empty when it is
        // swiped to, then nothing more.
        for step in 0..<5 {
            fake.deliver(latitude: 48.8634 + Double(step) * 0.001, longitude: 2.3270)
        }
        await waitUntil { store.locations.count == 5 }
        #expect(store.drawn.count == 2)

        // On screen: it catches up, then follows.
        store.setDrawing(true)
        #expect(store.drawn.count == 5)
        fake.deliver(latitude: 48.8690, longitude: 2.3270)
        await waitUntil { store.locations.count == 6 }
        #expect(store.drawn.count == 6)

        store.setDrawing(false)
        fake.deliver(latitude: 48.8700, longitude: 2.3270)
        await waitUntil { store.locations.count == 7 }
        #expect(store.drawn.count == 6)
        // The recap draws the whole route, thinned.
        #expect(store.thinned.count == 7)
    }

    @Test("Fixes a few metres apart are saved whole and drawn thinned")
    func drawnIsThinned() async {
        let fake = FakeRouteSource()
        let store = WatchRouteStore(source: fake.source)
        store.start(outing: UUID())
        store.setDrawing(true)
        await waitUntil { fake.openedStreams == 1 }

        // Thirty fixes about 2 m apart.
        for step in 0..<30 {
            fake.deliver(latitude: 48.8634 + Double(step) * 0.00002, longitude: 2.3270)
        }
        await waitUntil { store.locations.count == 30 }

        #expect(store.drawn.count < 10)
        #expect(store.drawn.first?.coordinate.latitude == store.locations.first?.coordinate.latitude)
        #expect(store.drawn.last?.coordinate.latitude == store.locations.last?.coordinate.latitude)

        store.reset()
        #expect(store.drawn.isEmpty)
        #expect(store.thinned.isEmpty)
    }

    /// The page has to say *why* nothing is drawn — waiting for GPS resolves
    /// on its own, a refusal never does.
    @Test("A refusal is reported and opens no stream")
    func refusal() async {
        let fake = FakeRouteSource()
        fake.granted = false
        let store = WatchRouteStore(source: fake.source)
        store.start(outing: UUID())

        await waitUntil { store.isDenied }
        #expect(fake.openedStreams == 0)
    }

    /// The recap is lot 3 of the issue, and it draws what was recorded: ending
    /// the outing stops the GPS but must not wipe the route.
    @Test("stop() closes the stream and keeps the route")
    func stopKeepsRoute() async {
        let fake = FakeRouteSource()
        let store = WatchRouteStore(source: fake.source)
        store.start(outing: UUID())
        await waitUntil { fake.openedStreams == 1 }
        fake.deliver(latitude: 48.8634, longitude: 2.3270)
        await waitUntil { store.locations.count == 1 }

        store.stop()

        await waitUntil { fake.terminatedStreams == 1 }
        fake.deliver(latitude: 48.8638, longitude: 2.3285)
        #expect(store.locations.count == 1)
    }

    @Test("reset() forgets the route and the refusal")
    func resetClears() async {
        let fake = FakeRouteSource()
        fake.granted = false
        let store = WatchRouteStore(source: fake.source)
        store.start(outing: UUID())
        await waitUntil { store.isDenied }

        store.reset()

        #expect(store.isDenied == false)
        #expect(store.locations.isEmpty)
    }

    /// A second outing must not start drawn on top of the first one.
    @Test("A new start begins from an empty route, on a fresh stream")
    func restartClears() async {
        let fake = FakeRouteSource()
        let store = WatchRouteStore(source: fake.source)
        store.start(outing: UUID())
        await waitUntil { fake.openedStreams == 1 }
        fake.deliver(latitude: 48.8634, longitude: 2.3270)
        await waitUntil { store.locations.count == 1 }

        store.start(outing: UUID())

        #expect(store.locations.isEmpty)
        await waitUntil { fake.openedStreams == 2 && fake.terminatedStreams == 1 }
    }
}

/// The accuracy rule both platforms share (issue #312).
@Suite("Route fix accuracy")
struct RouteRecorderAccuracyTests {
    private func fix(accuracy: CLLocationAccuracy) -> CLLocation {
        CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: 48.86, longitude: 2.33),
            altitude: 0,
            horizontalAccuracy: accuracy,
            verticalAccuracy: -1,
            timestamp: ManualClock.origin
        )
    }

    @Test("A GPS-grade fix is kept", arguments: [0.0, 5, 50])
    func keepsPreciseFixes(accuracy: CLLocationAccuracy) {
        #expect(RouteRecorder.isUsable(fix(accuracy: accuracy)))
    }

    /// Negative is CoreLocation's « invalid »; past 50 m is a guess that would
    /// draw a spike on the map.
    @Test("An invalid or coarse fix is dropped", arguments: [-1.0, 50.1, 65, 1_000])
    func dropsCoarseFixes(accuracy: CLLocationAccuracy) {
        #expect(RouteRecorder.isUsable(fix(accuracy: accuracy)) == false)
    }
}

/// The route follows the outing's lifetime, not a leg's (issue #312).
@Suite("Workout store drives the route")
struct WatchWorkoutRouteLifecycleTests {
    @Test("An outing opens the route; « Terminer » stops it; home forgets it")
    func followsTheOuting() async {
        let stub = WorkoutHealthKitStub()
        let fake = FakeRouteSource()
        let store = stub.makeStore(route: WatchRouteStore(source: fake.source))

        await store.start(activity: .walking)
        await waitUntil { fake.openedStreams == 1 }
        fake.deliver(latitude: 48.8634, longitude: 2.3270)
        await waitUntil { store.route.locations.count == 1 }

        await store.stop()
        await waitUntil { fake.terminatedStreams == 1 }
        #expect(store.route.locations.count == 1)

        store.reset()
        #expect(store.route.locations.isEmpty)
    }

    @Test("A session that dies on its own lets the GPS go")
    func failureStopsTheRoute() async {
        let stub = WorkoutHealthKitStub()
        let fake = FakeRouteSource()
        let store = stub.makeStore(route: WatchRouteStore(source: fake.source))
        await store.start(activity: .walking)
        await waitUntil { fake.openedStreams == 1 }

        store.handleSessionFailure("boom")

        await waitUntil { fake.terminatedStreams == 1 }
    }

    /// No session, no prompt: a start HealthKit refuses must not ask for the
    /// wearer's position on its way out.
    @Test("A refused start never asks for location")
    func refusedStartAsksNothing() async {
        let stub = WorkoutHealthKitStub()
        stub.startError = StubError()
        let fake = FakeRouteSource()
        let store = stub.makeStore(route: WatchRouteStore(source: fake.source))

        await store.start(activity: .walking)

        #expect(fake.authorizationRequests == 0)
    }
}

/// Saving the route with each leg's workout (issue #312, lot 2).
@Suite("Route saved with the workout")
struct WatchWorkoutRouteSaveTests {
    private func fix(at date: Date) -> CLLocation {
        CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: 48.86, longitude: 2.33),
            altitude: 35,
            horizontalAccuracy: 5,
            verticalAccuracy: 3,
            timestamp: date
        )
    }

    /// A split is dated at the detected boundary, in the past: the fixes after
    /// it belong to the next leg, and Santé would draw them on the wrong one.
    @Test("A leg keeps only the fixes inside its own dates, bounds included")
    func legSlice() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        let end = start.addingTimeInterval(600)
        let fixes = [-1.0, 0, 300, 600, 601].map { fix(at: start.addingTimeInterval($0)) }

        let leg = WorkoutEngine.routeFixes(fixes, from: start, to: end)

        #expect(leg.map(\.timestamp) == [0.0, 300, 600].map { start.addingTimeInterval($0) })
    }

    @Test("An inverted range yields nothing rather than trapping")
    func invertedRange() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        let fixes = [fix(at: start)]
        #expect(WorkoutEngine.routeFixes(fixes, from: start, to: start.addingTimeInterval(-1)).isEmpty)
    }

    @Test("« Terminer » hands the outing's fixes to the save")
    func stopHandsTheRoute() async {
        let stub = WorkoutHealthKitStub()
        let fake = FakeRouteSource()
        let store = stub.makeStore(route: WatchRouteStore(source: fake.source))
        await store.start(activity: .walking)
        await waitUntil { fake.openedStreams == 1 }
        fake.deliver(latitude: 48.8634, longitude: 2.3270)
        fake.deliver(latitude: 48.8638, longitude: 2.3285)
        await waitUntil { store.route.locations.count == 2 }

        await store.stop()

        #expect(stub.finishedRoutes.map(\.count) == [2])
    }

    /// A retry must save the same route the first attempt would have.
    @Test("A retried save carries the route again")
    func retryHandsTheRoute() async {
        let stub = WorkoutHealthKitStub()
        let fake = FakeRouteSource()
        let store = stub.makeStore(route: WatchRouteStore(source: fake.source))
        await store.start(activity: .walking)
        await waitUntil { fake.openedStreams == 1 }
        fake.deliver(latitude: 48.8634, longitude: 2.3270)
        await waitUntil { store.route.locations.count == 1 }
        stub.finishError = StubError()
        await store.stop()
        stub.finishError = nil

        await store.retrySave()

        #expect(stub.finishedRoutes.map(\.count) == [1, 1])
    }
}

/// The route through a crash (#1015).
@Suite("Watch route journal")
struct RouteJournalTests {
    private func journal() -> LocationJournal {
        LocationJournal(directory: FileManager.default.temporaryDirectory.appending(path: "RouteJournal-\(UUID().uuidString)"))
    }

    @Test("A session picked up after a crash keeps the fixes walked before it")
    func resumesTheRoute() async {
        let journal = journal()
        defer { journal.clear() }
        let outing = UUID()
        let fake = FakeRouteSource()
        let before = WatchRouteStore(source: fake.source, journal: journal)
        before.start(outing: outing)
        await waitUntil { fake.openedStreams == 1 }
        // A whole batch, then one more that the crash loses (#1481).
        let latitudes = (0...LocationJournal.batchSize).map { 48.8634 + Double($0) * 0.0004 }
        for latitude in latitudes { fake.deliver(latitude: latitude, longitude: 2.3270) }
        await waitUntil { journal.fixes(of: outing).count == LocationJournal.batchSize }

        let after = WatchRouteStore(source: FakeRouteSource().source, journal: journal)
        after.start(outing: outing, resuming: true)
        #expect(after.locations.map(\.coordinate.latitude) == Array(latitudes.prefix(LocationJournal.batchSize)))
    }

    @Test("A fresh outing, or one put away, keeps nothing")
    func freshStartForgets() async {
        let journal = journal()
        defer { journal.clear() }
        let outing = UUID()
        journal.append([LocationFix(CLLocation(latitude: 48.86, longitude: 2.33))], to: outing)

        let store = WatchRouteStore(source: FakeRouteSource().source, journal: journal)
        store.start(outing: UUID())
        #expect(journal.fixes(of: outing).isEmpty)

        journal.append([LocationFix(CLLocation(latitude: 48.86, longitude: 2.33))], to: outing)
        store.reset()
        #expect(journal.fixes(of: outing).isEmpty)
    }

    @Test("A line cut short by the crash is skipped, the others kept")
    func truncatedLine() throws {
        let journal = journal()
        defer { journal.clear() }
        let outing = UUID()
        journal.append([LocationFix(CLLocation(latitude: 48.86, longitude: 2.33))], to: outing)
        let file = journal.directory.appending(path: "\(outing.uuidString).jsonl")
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(#"{"latitude":48."#.utf8))
        try handle.close()
        #expect(journal.fixes(of: outing).count == 1)
    }
}
