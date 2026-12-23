import CoreLocation
import FouleeDomain
import Foundation

/// What the wrist tells the phone, and how often (issues #278, #334).
///
/// **Not one message per second.** HealthKit caches what a mirrored session
/// sends and wakes the iOS app *periodically* — potentially minutes apart —
/// so everything sent between two wakes is discarded whatever it was. A higher
/// rate buys no freshness at all, and costs CPU on a watch already running a
/// session, a motion stream and a per-second clock. Apple documents that a
/// workout app can be suspended for excessive CPU use; this is not the place
/// to spend it.
///
/// So: one snapshot every `mirrorInterval`, plus the moments that carry
/// information a tick cannot — the outing starting, the sport changing, the
/// outing ending.
extension WatchWorkoutStore {
    /// The figures a tick or a switch may send: the outing's, while it runs
    /// and is not ending. `stop()` sends its own final snapshot, marked
    /// ended, and nothing may follow it (issue #436).
    var mirrorableMetrics: WatchWorkoutMetrics? {
        guard case .active(let metrics) = state, !isEnding else { return nil }
        return metrics
    }

    /// Long enough to be free, short enough that a phone woken at any moment
    /// finds something recent. Nothing hangs on the exact figure — the phone
    /// dates what it shows.
    static let mirrorInterval: TimeInterval = 8
    /// The interval once a send went unheard (#1480): an iPhone out of range
    /// or not mirroring is asked again now and then, not every few seconds
    /// over the whole route.
    static let unheardMirrorInterval: TimeInterval = 60

    /// Send if the interval has elapsed. Called from every HealthKit delivery,
    /// which is far more often than this fires.
    ///
    /// Riding on `ingest` rather than a timer of its own is deliberate: a timer
    /// is another wakeup, and there is nothing to say when HealthKit has said
    /// nothing. If deliveries stop, the phone stops hearing — and shows the age
    /// of what it last heard, which is the truth.
    /// **Only while the outing is running.** A periodic send from an ended
    /// session would carry `isEnded: false` and un-end, on the phone, an outing
    /// that is over. That includes the seconds spent saving after « Arrêter »
    /// (issue #436): the state is still `.active`, but the end has been sent.
    ///
    /// **Only while a phone may listen** (#1480): nothing is built for a leg
    /// whose mirror iOS refused, and an unheard send spaces the next ones.
    func mirrorIfDue(at now: Date) async {
        guard !isMirrorRefused, let metrics = mirrorableMetrics else { return }
        let interval = isMirrorUnheard ? Self.unheardMirrorInterval : Self.mirrorInterval
        if let last = lastMirrorSendAt, now.timeIntervalSince(last) < interval {
            return
        }
        await mirrorNow(metrics, at: now, isEnded: false)
    }

    /// Carry out what the phone asked (issue #282).
    ///
    /// It goes through `stop()`, which is the point of the whole exercise:
    /// ending the session from here would skip closing the leg in flight,
    /// folding the outing's figures, telling the phone it is over, saving, and
    /// keeping the builder alive for « Réessayer ». The phone holds a remote
    /// control, not a second engine.
    ///
    /// Filtered by leg like every other callback (issue #290): a command that
    /// arrives on a session we have already abandoned is not about the outing
    /// we are recording now.
    func handle(_ command: MirrorCommand, from session: ObjectIdentifier?) async {
        guard isCurrentLeg(session: session) else {
            FouleeLog.session.notice("commande ignorée, jambe abandonnée")
            return
        }
        switch command {
        case .stop:
            FouleeLog.session.notice("arrêt demandé par l'iPhone")
            await stop()
        case .pause:
            FouleeLog.session.notice("pause demandée par l'iPhone")
            pause()
        case .resume:
            FouleeLog.session.notice("reprise demandée par l'iPhone")
            resume()
        }
    }

    /// The sport changed — say so at once rather than let the phone name the
    /// previous one for up to an interval.
    ///
    /// Dated `.now`, **never the boundary**. A split is back-dated by up to
    /// `minimumLegDuration`, so a snapshot stamped with the boundary would be
    /// older than the last periodic send and the phone would drop it on its
    /// newest-wins rule — the send would look done and change nothing.
    func mirrorSwitch() async {
        guard let metrics = mirrorableMetrics else { return }
        await mirrorNow(metrics, at: date.now, isEnded: false)
    }

    /// Send regardless of the interval — for the moments that carry something a
    /// tick cannot.
    ///
    /// The metrics are passed in rather than read from `state`, because the
    /// most important send of all, the outing's end, carries the summary's
    /// figures: `sendToRemoteWorkoutSession` needs a session that is still
    /// alive, so the final snapshot has to go out ahead of `end()` and
    /// `finishWorkout()`.
    func mirrorNow(_ metrics: WatchWorkoutMetrics, at now: Date, isEnded: Bool) async {
        #if DEBUG
        // Capture mode (issue #239): the seeded session is a fiction. Sending
        // it would push fabricated figures to a real paired iPhone.
        guard !WatchScreenshotMode.isActive else { return }
        #endif
        guard let handle = sessionHandle,
              let data = await Self.mirrorPayload(metrics, route: route.locations, at: now, isEnded: isEnded)
        else { return }
        lastMirrorSendAt = now
        do {
            // Bounded (#972): `stop()` awaits this send before saving.
            try await bounded(Self.sideDeadline) { try await handle.sendToRemote(data) }
            isMirrorUnheard = false
        } catch {
            isMirrorUnheard = true
            // The ordinary case, not the exception: no phone is mirroring.
            // Swallowed on purpose — a wrist that cannot reach a phone is still
            // a wrist that is recording perfectly well.
            FouleeLog.session.notice(
                "snapshot non transmis : \(error.localizedDescription, privacy: .public)"
            )
        }
    }

    /// The snapshot as the phone receives it, with the whole route cut at
    /// the legs, thinned and encoded: off the main actor (#786), every few
    /// seconds over thousands of fixes. The same portions the « Plan » page
    /// draws, so the phone's map agrees with the wrist about which stretch
    /// was run (issue #334).
    @concurrent
    nonisolated private static func mirrorPayload(
        _ metrics: WatchWorkoutMetrics,
        route: [CLLocation],
        at now: Date,
        isEnded: Bool
    ) async -> Data? {
        var snapshot = metrics.snapshot(at: now, isEnded: isEnded)
        snapshot.route = MirroredRoutePortion.mirrored(
            WatchRoutePortion.portions(of: route, legs: metrics.legs, current: metrics.activity)
        )
        return try? JSONEncoder().encode(snapshot)
    }
}
