import Dependencies
import FouleeDomain
import FouleeLiveActivityModel
import Foundation
import Observation

/// What the phone knows about the outing running on the wrist (issue #277).
///
/// A singleton, and observed at process start rather than when a screen
/// appears: HealthKit can relaunch a terminated app to deliver a mirror, and on
/// that path no UI is ever mounted. `FouleeApp.startMirrorObserverOnce` is what
/// starts it, for the same reason `startGarminConnectIQOnce` exists.
///
/// **This is the half that can be tested.** The stream it consumes comes from
/// `MirroredWorkoutClient`, which in production talks to a real watch and in a
/// test is whatever the test says — so every rule below (a switch of sport
/// replaces rather than stacks, an end clears, a late end after a new start is
/// not an end) is asserted, while the HealthKit wiring behind it is not and
/// cannot be.
@Observable
final class MirroredSessionStore {
    static let shared = MirroredSessionStore()

    /// The leg currently mirrored, or `nil` when the wrist is idle.
    private(set) var session: MirroredSession?

    /// When the **outing** began, across legs.
    ///
    /// Not `session.startedAt`. A change of sport closes one session and opens
    /// another (issue #265), so the mirrored leg's own start jumps forward mid
    /// outing — a clock built on it would reset to zero every time the wearer
    /// broke into a run. This is the first leg's start, kept until the wrist
    /// goes idle.
    private(set) var outingStartedAt: Date?

    /// The last figures the wrist stated (issue #278).
    ///
    /// `nil` while the phone knows a session is running but has not been told
    /// any numbers yet — which is a real state, not a transient one: HealthKit
    /// may take minutes to deliver the first batch. The screen says « en
    /// attente » rather than drawing zeros that look measured.
    private(set) var figures: SessionSnapshot?

    /// The newest `sentAt` ever seen, kept **across outings**.
    ///
    /// Separate from `figures` because the two have different lifetimes, and
    /// conflating them was a real bug: clearing the figures at the end of an
    /// outing also cleared the high-water mark, so the first stale snapshot to
    /// arrive afterwards — and HealthKit delivers in *batches*, so there are
    /// usually several in flight — would be accepted and put a finished session
    /// back on screen.
    ///
    /// Never reset. A later outing sends later dates by construction, so a
    /// monotonic bound costs nothing and cannot lock anything out.
    @ObservationIgnored private var newestSentAt: Date?

    /// Where the last ended outing began (issue #436).
    ///
    /// A snapshot of that outing sent after its end — a periodic send that
    /// left the wrist while it was saving — is newer than everything held, so
    /// `newestSentAt` lets it through, and it used to put the finished outing
    /// back on screen and ask for a new Live Activity.
    ///
    /// An outing's start only ever moves later (each pause pushes it back), and
    /// the next outing begins after this one did: so a start no later than
    /// this one names the outing that is over.
    @ObservationIgnored private var endedOutingStartedAt: Date?

    /// The wrist has said nothing for longer than `MirrorSilence` allows
    /// (#1590): off, or out of reach. The outing is no longer announced; its
    /// screen says so, and the wrist's next word brings it back.
    private(set) var isSilent = false

    /// When the wrist was last heard, on this device's clock.
    @ObservationIgnored private var heardAt: Date?

    /// Waits for the silence's bound; started over at each word.
    @ObservationIgnored private var silenceWatch: Task<Void, Never>?

    /// A start asked of the watch from here (#911): what « Démarrer sur ma
    /// Watch » shows until the wrist answers with a mirror, or doesn't.
    private(set) var watchStart = WatchStart.idle

    /// How long the wrist gets to answer before the button says it didn't.
    static let watchStartTimeout: Duration = .seconds(15)

    @ObservationIgnored
    @Dependency(\.mirroredWorkout) private var client

    @ObservationIgnored
    @Dependency(\.continuousClock) private var clock

    @ObservationIgnored
    @Dependency(\.garminConnectIQ) private var garminConnectIQ

    @ObservationIgnored
    @Dependency(\.date) private var date

    /// Consume the mirror stream until cancelled. One caller, at process start.
    ///
    /// `onChange` runs after every event, once the store is up to date — the
    /// Lock Screen hook of issue #275. A parameter rather than a call inside
    /// `apply`, so the rules stay testable without ActivityKit. It also runs
    /// when the wrist goes silent (#1590).
    func observe(onChange: @escaping @MainActor (MirroredSessionStore) async -> Void = { _ in }) async {
        for await event in client.events() {
            apply(event)
            await onChange(self)
            watchSilence(onChange: onChange)
        }
    }

    /// Consume the Garmin watch's session states until cancelled (ADR 0009,
    /// D7). One caller, at process start. `onChange` is the Lock Screen hook,
    /// as for the Apple Watch.
    func observeGarmin(onChange: @escaping @MainActor (MirroredSessionStore) async -> Void = { _ in }) async {
        for await state in garminConnectIQ.sessionStates() {
            apply(.garmin(state))
            await onChange(self)
            watchSilence(onChange: onChange)
        }
    }

    /// Internal rather than private: it is the whole behaviour of this type,
    /// and driving it directly is what lets a test state the rules without
    /// standing up a stream.
    func apply(_ event: MirroredSessionEvent) {
        switch event {
        case .started(let mirrored):
            // The outing's clock survives the leg's. Only a mirror arriving
            // while the wrist was idle starts a new one.
            if outingStartedAt == nil { outingStartedAt = mirrored.startedAt }
            session = mirrored
            heard()
        case .snapshot(let snapshot):
            apply(snapshot, from: .appleWatch)
        case .garmin(let snapshot):
            apply(snapshot, from: .garmin)
        case .ended:
            clear()
        }
    }

    /// Newest wins, and the outing's own clock comes from the wrist rather than
    /// from the leg the phone happens to be mirroring.
    ///
    /// Out-of-order arrivals are ordinary here: HealthKit hands over everything
    /// that accumulated since the last wake, and promises delivery rather than
    /// sequence. Comparing `sentAt` is what keeps a stale batch from rewinding
    /// the counters on screen.
    ///
    /// An end dated the same as the figures held still ends: the Garmin watch
    /// dates to the second, and its end can leave in the second of a periodic
    /// state.
    private func apply(_ snapshot: SessionSnapshot, from device: MirroredDevice) {
        if let newest = newestSentAt,
           newest > snapshot.sentAt || (newest == snapshot.sentAt && !snapshot.isEnded) {
            return
        }
        if !snapshot.isEnded, let ended = endedOutingStartedAt,
           snapshot.outingStartedAt <= ended {
            return
        }
        newestSentAt = snapshot.sentAt
        figures = snapshot
        heard()
        outingStartedAt = snapshot.outingStartedAt
        // Figures can arrive before — or instead of — the mirror that should
        // have announced the session. Believing them is better than showing
        // nothing while the wrist is plainly recording.
        if session == nil, !snapshot.isEnded {
            session = MirroredSession(
                startedAt: snapshot.outingStartedAt,
                activity: snapshot.activity,
                device: device
            )
        }
        session?.activity = snapshot.activity
        // The wrist saying so is the end. The alternative — an
        // `HKWorkoutType` observer in `.immediate` — fires on every
        // `finishWorkout()` since issue #265, so it would announce the end of
        // the outing at the first walk→run switch.
        if snapshot.isEnded { clear() }
    }

    private func clear() {
        if let outingStartedAt { endedOutingStartedAt = outingStartedAt }
        session = nil
        outingStartedAt = nil
        figures = nil
        heardAt = nil
        isSilent = false
    }

    /// Whether the wrist is recording something right now, as far as the
    /// phone can tell: a wrist gone silent is not announced (#1590).
    var isMirroring: Bool { session != nil && !isSilent }

    /// The wrist the home announces an outing on.
    var announcedDevice: MirroredDevice? { isMirroring ? session?.device : nil }

    /// Whether there is a watch app to start a session on (issue #283).
    var canStartOnWatch: Bool { client.isWatchAppInstalled() }

    /// Wake the watch and ask it to start (issue #283).
    ///
    /// **The phone measures nothing.** It hands a configuration to the wrist,
    /// which opens the session and mirrors it back — the same one-way street as
    /// everything else here, taken from the other end.
    ///
    /// Why bother, when the phone can record a walk itself? Because the wrist
    /// records a *better* one: real HealthKit samples, heart rate, and the
    /// leg-by-leg split of issue #265, none of which the phone can produce.
    ///
    /// Nothing is assumed about the outcome. If the watch never wakes, no
    /// mirror arrives and the screen simply never opens — which is why the
    /// failure is logged rather than swallowed.
    ///
    /// Since #911 the button says so: « starting » at once, then the session
    /// screen when the mirror arrives (`takeWatchStart`), or a failure the
    /// person can act on once `watchStartTimeout` has passed without one.
    func startOnWatch(_ activity: SessionActivity) async {
        watchStart = .starting
        do {
            try await client.startWatchSession(activity)
            FouleeLog.session.notice("démarrage demandé à la Watch")
        } catch {
            FouleeLog.session.error(
                "démarrage Watch refusé : \(error.localizedDescription, privacy: .public)"
            )
            if watchStart == .starting { watchStart = .failed }
            return
        }
        try? await clock.sleep(for: Self.watchStartTimeout)
        if watchStart == .starting, !isMirroring { watchStart = .failed }
    }

    /// Whether the mirror that just arrived answers a start asked from here:
    /// then the session screen opens by itself (#911). Consumed once.
    func takeWatchStart() -> Bool {
        guard watchStart == .starting else { return false }
        watchStart = .idle
        return true
    }

    /// The failure read, or another start about to be asked.
    func clearWatchStartFailure() {
        if watchStart == .failed { watchStart = .idle }
    }

    /// Ask the wrist to end the outing (issue #282).
    ///
    /// **Nothing is changed here.** The phone does not end anything — it asks,
    /// and the watch's own `stop()` does the closing, the folding, the saving
    /// and the « Réessayer ». The display goes away when the wrist says the
    /// outing is over, not when the button is tapped, because until then it
    /// is not over.
    ///
    /// A refusal is ordinary rather than exceptional: the wrist may have
    /// stopped a second before the tap landed. Logged, not surfaced.
    ///
    /// A Garmin watch gets a command message instead (ADR 0009, D7), fire and
    /// forget: its end comes back through its outbox like any other.
    ///
    /// Returns whether the request left the phone (#1419), so the screen can
    /// say the watch is out of reach and offer « Arrêter » again.
    @discardableResult
    func requestStop() async -> Bool {
        if session?.device == .garmin {
            garminConnectIQ.requestStop()
            FouleeLog.session.notice("arrêt demandé à la Garmin")
            return true
        }
        do {
            try await client.send(.stop)
            FouleeLog.session.notice("arrêt demandé à la Watch")
            return true
        } catch {
            FouleeLog.session.notice(
                "arrêt non transmis : \(error.localizedDescription, privacy: .public)"
            )
            return false
        }
    }
}

extension MirroredSessionStore {
    /// « Pause » or « Reprendre » on the iPhone (#1049): asked of the Apple
    /// Watch, which pauses and says so in its next snapshot. A Garmin watch
    /// has no such command. Returns whether the request left the phone (#1419).
    @discardableResult
    func requestPause(_ pausing: Bool) async -> Bool {
        guard session?.device != .garmin else { return false }
        do {
            try await client.send(pausing ? .pause : .resume)
            return true
        } catch {
            FouleeLog.session.notice(
                "pause non transmise : \(error.localizedDescription, privacy: .public)"
            )
            return false
        }
    }
}

/// « Pause » / « Reprendre » from the Live Activity, Siri or Raccourcis
/// (#1317), asked of the Apple Watch as the iPhone's own buttons do.
extension MirroredSessionStore: PausableOuting {
    func setPaused(_ paused: Bool) async -> OutingPauseOutcome? {
        guard let session else { return nil }
        guard session.device != .garmin else { return .unavailable }
        if figures?.isPaused == paused { return .unchanged }
        await requestPause(paused)
        return .changed
    }
}

/// The mirror's bound (#1590): the other direction of ADR 0029 D5.
extension MirroredSessionStore {
    /// The wrist spoke: the outing is believed again, from now.
    private func heard() {
        heardAt = date.now
        isSilent = false
    }

    /// Whether the wrist has been silent past its bound, read now. Returns
    /// whether that changed what the store says.
    @discardableResult
    func checkSilence() -> Bool {
        guard session != nil, !isSilent, let heardAt else { return false }
        guard MirrorSilence.isSilent(heardAt: heardAt, isPaused: figures?.isPaused == true, now: date.now) else {
            return false
        }
        isSilent = true
        FouleeLog.session.notice("miroir : la montre ne répond plus")
        return true
    }

    /// Wait for the bound after the word just heard, then say the wrist is
    /// silent. The wait runs on a continuous clock, which a suspended app
    /// does not stop: it is over, if due, when the app runs again.
    private func watchSilence(onChange: @escaping @MainActor (MirroredSessionStore) async -> Void) {
        silenceWatch?.cancel()
        silenceWatch = Task { [weak self] in
            while let wait = self?.silenceWait {
                guard (try? await self?.clock.sleep(for: .seconds(wait))) != nil, !Task.isCancelled else { return }
                guard let self, checkSilence() else { continue }
                await onChange(self)
            }
        }
    }

    /// How long before the silence is checked again; `nil` once there is
    /// nothing left to wait for. Never under a second, so a clock that
    /// disagrees with the date by a moment only delays the check.
    private var silenceWait: TimeInterval? {
        guard session != nil, !isSilent, let heardAt else { return nil }
        return max(1, MirrorSilence.remaining(heardAt: heardAt, isPaused: figures?.isPaused == true, now: date.now))
    }
}

/// Where a start asked of the watch from the iPhone stands (#911).
nonisolated enum WatchStart: Equatable, Sendable {
    case idle
    /// Asked, no mirror yet.
    case starting
    /// The watch refused, or never answered in time.
    case failed
}
