import CoreLocation
import FouleeDomain
import Foundation

/// The phone's session, shown and steered from the wrist (issue #342).
///
/// The phone stays the only recorder — one session, one workout in Santé. The
/// wrist is told the session's state and sends commands back; nothing here
/// waits for it.
extension ActiveSessionStore {
    /// How often a session in flight is retold while nothing else changes.
    /// The clock runs on its own at the wrist from `timerBasis`; this only
    /// carries the counters and the route.
    static let watchInterval: TimeInterval = 3

    /// The session in flight, for a command that arrives from the wrist.
    ///
    /// The store belongs to the screen that shows it; a message from the watch
    /// lands in `PhoneWatchSync`, which has no screen. Weak, so a closed
    /// screen leaves nothing behind to steer.
    private(set) static weak var current: ActiveSessionStore?

    /// Tell the wrist where the session stands — now, whatever the interval.
    /// Called at every change of phase.
    ///
    /// Back to idle, a store withdraws what it told — and only a store that
    /// told something: a screen opened and closed without a walk has nothing
    /// to take back.
    func tellWatch() {
        guard case .idle = state else {
            Self.current = self
            lastWatchUpdateAt = date.now
            watchLive.publish(watchSnapshot(at: date.now))
            return
        }
        guard lastWatchUpdateAt != nil else { return }
        if Self.current === self { Self.current = nil }
        lastWatchUpdateAt = nil
        watchLive.publish(nil)
    }

    /// Retell a session in flight once `watchInterval` has passed. Called on
    /// every tick of the clock. Live only (#1039): the phase has not changed,
    /// so the context the wrist reads later stays as it is.
    ///
    /// The route is thinned and the snapshot encoded off the main actor
    /// (#786): every few seconds, over a route of thousands of points. A
    /// change of phase told meanwhile is newer, and the wrist keeps the
    /// newest. Nothing is built for a wrist that does not listen (#1480).
    func tellWatchIfDue() async {
        guard let last = lastWatchUpdateAt else { return tellWatch() }
        let now = date.now
        guard now.timeIntervalSince(last) >= Self.watchInterval, let (session, phase) = watchPhase else { return }
        lastWatchUpdateAt = now
        guard watchLive.isListening() else { return }
        await Self.retell(session: session, phase: phase, route: route, at: now, to: watchLive)
    }

    @concurrent
    nonisolated private static func retell(
        session: SessionRecord,
        phase: SessionSnapshot.Phase,
        route: [Coordinate],
        at now: Date,
        to watchLive: WatchLiveClient
    ) async {
        watchLive.retell(snapshot(of: session, phase: phase, route: route, at: now))
    }

    /// The session as the wrist shows it, or `nil` when there is none.
    func watchSnapshot(at now: Date) -> SessionSnapshot? {
        guard let (session, phase) = watchPhase else { return nil }
        return Self.snapshot(of: session, phase: phase, route: route, at: now)
    }

    /// The session in flight and its phase as the wrist names it.
    private var watchPhase: (SessionRecord, SessionSnapshot.Phase)? {
        switch state {
        case .idle:
            nil
        case .active(let live):
            (live, .active)
        case .paused(let held):
            (held, .paused)
        case .stopping(let done), .finished(let done):
            (done, .ended)
        }
    }

    nonisolated private static func snapshot(
        of session: SessionRecord,
        phase: SessionSnapshot.Phase,
        route: [Coordinate],
        at now: Date
    ) -> SessionSnapshot {
        SessionSnapshot(
            sentAt: now,
            outingStartedAt: now.addingTimeInterval(-session.elapsed),
            activity: session.activity,
            phase: phase,
            steps: session.steps,
            distanceMeters: session.distanceMeters,
            activeCalories: session.estimatedCalories,
            route: phase == .ended ? [] : MirroredRoutePortion.thinning(
                [(activity: session.activity, points: route.map(\.locationCoordinate))]
            )
        )
    }

    /// Carry out what the wrist asked. `false` when the session is not in a
    /// state to obey — it ended, or was already paused a second before.
    func perform(_ command: PhoneSessionCommand) async -> Bool {
        switch (command, state) {
        case (.pause, .active):
            await pause()
        case (.resume, .paused):
            resume()
        case (.stop, .active), (.stop, .paused):
            await stop()
        default:
            return false
        }
        return true
    }
}
