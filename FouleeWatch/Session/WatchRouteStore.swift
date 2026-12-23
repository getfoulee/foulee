@preconcurrency import CoreLocation
import FouleeDomain
import FouleeHealth
import Observation

/// The app's contact with CoreLocation during an outing, as two closures
/// (issue #312).
///
/// Hand-written for the same reason as `MotionActivityClient`: the watch
/// target links no dependency container, and through the real CoreLocation
/// the store's lifetime rules would only be reachable on a wrist.
nonisolated struct WatchRouteSource: Sendable {
    /// Asks once, answers whether a position may be read.
    var requestAuthorization: @MainActor () async -> Bool
    /// Usable fixes until the consumer stops iterating.
    var updates: @Sendable () -> AsyncStream<CLLocation>

    static let live = WatchRouteSource(
        requestAuthorization: { await RouteRecorder.shared.requestAuthorization() },
        updates: { RouteRecorder.updates() }
    )
}

/// The path walked so far: drawn on the session's « Plan » page, and saved
/// with each leg's workout (issue #312).
///
/// Its own observable rather than a field of `WatchWorkoutMetrics`: the metrics
/// are rebuilt on every HealthKit batch and compared whole, and a route grows
/// to a thousand points over an hour. Kept here, only the page that draws it
/// redraws when it grows.
///
/// **Writes nothing itself.** It holds the outing's fixes; `WatchWorkoutStore`
/// hands them to each leg as it is saved, and whatever happens here, the
/// outing goes on.
@Observable
final class WatchRouteStore {
    /// Every usable fix of the outing, oldest first. Whole `CLLocation`s, not
    /// coordinates: Santé wants each fix's time, accuracy and altitude.
    private(set) var locations: [CLLocation] = []
    /// Hears each fix kept, for a trace (#727).
    var onFix: ((CLLocation) -> Void)?
    /// The wearer refused location access — the page says so instead of
    /// waiting forever for a first fix.
    private(set) var isDenied = false

    @ObservationIgnored private let source: WatchRouteSource
    /// Where the fixes are kept for a relaunch (#1015); none in a test that
    /// is not about it.
    @ObservationIgnored private let journal: RouteJournal?
    @ObservationIgnored private var recording: Task<Void, Never>?

    init(source: WatchRouteSource = .live, journal: RouteJournal? = nil) {
        self.source = source
        self.journal = journal
    }

    /// Start the route of `outing`: afresh, or after a crash, from the fixes
    /// kept before it (#1015). Asks for access the first time — at the start
    /// of an outing, the moment the request explains itself.
    func start(outing: UUID, resuming: Bool = false) {
        stop()
        isDenied = false
        if resuming {
            locations = journal?.fixes(of: outing) ?? []
        } else {
            locations = []
            journal?.clear()
        }
        recording = Task { [weak self, source, journal] in
            let granted = await source.requestAuthorization()
            // The outing may have ended while the prompt was on screen.
            guard !Task.isCancelled else { return }
            guard granted else {
                self?.isDenied = true
                FouleeLog.route.notice("tracé : position refusée")
                return
            }
            // Kept a few at a time (#1481); a stopped outing needs no journal.
            var pending: [CLLocation] = []
            for await fix in source.updates() {
                self?.locations.append(fix)
                self?.onFix?(fix)
                pending.append(fix)
                guard pending.count >= RouteJournal.batchSize else { continue }
                let batch = pending
                pending = []
                await journal?.write(batch, to: outing)
            }
        }
    }

    /// Stop recording and keep what was drawn — the outing is over, not
    /// forgotten. Idempotent.
    func stop() {
        recording?.cancel()
        recording = nil
    }

    /// Forget the route, back to the home screen: the outing is put away,
    /// and so are the fixes kept for a relaunch.
    func reset() {
        stop()
        locations = []
        isDenied = false
        journal?.clear()
    }
}
