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
    /// Lowers the GPS for a pause by hand, and restores it at the resume.
    var setPaused: @MainActor (Bool) -> Void = { _ in }

    static let live = WatchRouteSource(
        requestAuthorization: { await RouteRecorder.shared.requestAuthorization() },
        updates: { RouteRecorder.updates() },
        setPaused: { RouteRecorder.shared.setPaused($0) }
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
    /// coordinates: Santé wants each fix's time, accuracy and altitude. What
    /// is saved, never what is drawn.
    private(set) var locations: [CLLocation] = []
    /// What the « Plan » page draws: the route thinned, and moved on only
    /// while the page is on screen (`setDrawing`). A fix arrives every
    /// second; a page nobody reads is not drawn again for each of them.
    private(set) var drawn: [CLLocation] = []
    /// Hears each fix kept, for a trace (#727).
    var onFix: ((CLLocation) -> Void)?
    /// The wearer refused location access — the page says so instead of
    /// waiting forever for a first fix.
    private(set) var isDenied = false

    @ObservationIgnored private let source: WatchRouteSource
    /// Where the fixes are kept for a relaunch (#1015); none in a test that
    /// is not about it.
    @ObservationIgnored private let journal: LocationJournal?
    @ObservationIgnored private var recording: Task<Void, Never>?
    /// The outing is paused by hand: no fix is kept or heard.
    @ObservationIgnored private var isPaused = false
    /// The route thinned as the fixes arrive, once, rather than cut again
    /// from every fix at each draw.
    @ObservationIgnored private var trace = DrawnRoute()
    /// The « Plan » page is on screen.
    @ObservationIgnored private var isDrawing = false

    /// The whole route thinned, for the recap's map.
    var thinned: [CLLocation] { trace.fixes }

    init(source: WatchRouteSource = .live, journal: LocationJournal? = nil) {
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
            locations = journal?.fixes(of: outing).map(\.location) ?? []
        } else {
            locations = []
            journal?.clear()
        }
        trace = DrawnRoute(locations)
        drawn = trace.fixes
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
                // A fix on its way when the pause was asked is a pause's too.
                if self?.isPaused == true { continue }
                self?.keep(fix)
                pending.append(fix)
                guard pending.count >= LocationJournal.batchSize else { continue }
                let batch = pending.map(LocationFix.init)
                pending = []
                await journal?.write(batch, to: outing)
            }
        }
    }

    private func keep(_ fix: CLLocation) {
        locations.append(fix)
        trace.append(fix)
        // Off screen the page still gets its first line, so it is not empty
        // when it is swiped to.
        if isDrawing || drawn.count < 2 { drawn = trace.fixes }
        onFix?(fix)
    }

    /// Whether the « Plan » page is on screen: the route drawn follows the
    /// fixes only then, and catches up as the page comes back.
    func setDrawing(_ drawing: Bool) {
        guard drawing != isDrawing else { return }
        isDrawing = drawing
        if drawing { drawn = trace.fixes }
    }

    /// A pause by hand: the GPS is lowered and the fixes of the pause stay
    /// out of the route, until the resume. Only by hand: a ride that paused
    /// itself resumes from the speed of the fixes that follow (#843), so it
    /// keeps them coming.
    func setPaused(_ paused: Bool) {
        guard paused != isPaused else { return }
        isPaused = paused
        source.setPaused(paused)
    }

    /// Stop recording and keep what was drawn — the outing is over, not
    /// forgotten. Idempotent. The next outing starts with nothing paused.
    func stop() {
        recording?.cancel()
        recording = nil
        setPaused(false)
    }

    /// Forget the route, back to the home screen: the outing is put away,
    /// and so are the fixes kept for a relaunch.
    func reset() {
        stop()
        locations = []
        trace = DrawnRoute()
        drawn = []
        isDenied = false
        journal?.clear()
    }
}
