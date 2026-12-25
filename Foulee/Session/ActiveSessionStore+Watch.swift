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

    /// Tell the wrist where the session stands — now, whatever the interval.
    /// Called at every change of phase, with the whole route.
    ///
    /// Back to idle, a store withdraws what it told — and only a store that
    /// told something: a screen opened and closed without a walk has nothing
    /// to take back.
    func tellWatch() {
        guard case .idle = state else {
            watchTelling.lastUpdateAt = date.now
            watchLive.publish(watchSnapshot(at: date.now))
            return
        }
        guard watchTelling.lastUpdateAt != nil else { return }
        watchTelling = WatchTelling()
        watchLive.publish(nil)
    }

    /// Retell a session in flight once `watchInterval` has passed. Called on
    /// every tick of the clock. Live only (#1039): the phase has not changed,
    /// so the context the wrist reads later stays as it is.
    ///
    /// The figures go every time. The route, thinned as its fixes arrive,
    /// goes when it is due (`RetoldRoute`), and every time to a wrist that
    /// does not keep the one it holds. The snapshot is encoded off the main
    /// actor (#786). A change of phase told meanwhile is newer, and the wrist
    /// keeps the newest. Nothing is built for a wrist that does not listen
    /// (#1480).
    func tellWatchIfDue() async {
        guard let last = watchTelling.lastUpdateAt else { return tellWatch() }
        let now = date.now
        guard now.timeIntervalSince(last) >= Self.watchInterval, let (session, phase) = watchPhase else { return }
        watchTelling.lastUpdateAt = now
        guard watchLive.isListening() else { return }
        watchTelling.route.take(route)
        let carriesRoute = !watchLive.keepsRoute() || watchTelling.route.isDue(at: now)
        if carriesRoute { watchTelling.route.markTold(at: now) }
        let portions = carriesRoute ? watchTelling.route.portions(as: session.activity) : nil
        await Self.retell(session: session, phase: phase, route: portions, at: now, to: watchLive)
    }

    @concurrent
    nonisolated private static func retell(
        session: SessionRecord,
        phase: SessionSnapshot.Phase,
        route: [MirroredRoutePortion]?,
        at now: Date,
        to watchLive: WatchLiveClient
    ) async {
        watchLive.retell(snapshot(of: session, phase: phase, route: route, at: now))
    }

    /// The session as the wrist shows it, with its whole route, or `nil`
    /// when there is none.
    func watchSnapshot(at now: Date) -> SessionSnapshot? {
        guard let (session, phase) = watchPhase else { return nil }
        watchTelling.route.take(route)
        watchTelling.route.markTold(at: now)
        return Self.snapshot(of: session, phase: phase, route: watchTelling.route.portions(as: session.activity), at: now)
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

    /// `route` is `nil` when the wrist keeps the one it holds. An outing
    /// that ended has no route to show any more.
    nonisolated private static func snapshot(
        of session: SessionRecord,
        phase: SessionSnapshot.Phase,
        route: [MirroredRoutePortion]?,
        at now: Date
    ) -> SessionSnapshot {
        var snapshot = SessionSnapshot(
            sentAt: now,
            outingStartedAt: now.addingTimeInterval(-session.elapsed),
            activity: session.activity,
            phase: phase,
            steps: session.steps,
            distanceMeters: session.distanceMeters,
            activeCalories: session.estimatedCalories,
            route: phase == .ended ? [] : route ?? []
        )
        snapshot.keepsRoute = phase != .ended && route == nil
        return snapshot
    }

    /// Carry out what the wrist asked, handed over by `SessionOwner`: a
    /// message from the watch lands in `PhoneWatchSync`, which has no screen.
    /// `false` when the session is not in a state to obey: it ended, or was
    /// already paused a second before.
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

/// What the store remembers of what it told the wrist.
nonisolated struct WatchTelling {
    /// When the wrist was last told; paces `tellWatchIfDue`.
    var lastUpdateAt: Date?
    /// The outing's route, thinned as it grows, and when it was last told.
    var route = RetoldRoute()
}
