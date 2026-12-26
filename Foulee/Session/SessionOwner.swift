import Dependencies
import FouleeDomain
import FouleeLiveActivityModel
import Foundation
import Observation

/// Holds the iPhone's outing for the life of the process.
///
/// Created at launch, like the mirror's observer: iOS can wake a killed app in
/// the background for the Lock Screen's « Pause », Siri or a command from the
/// watch, and on that path no screen is ever mounted. The outing iOS kept
/// running is taken back here, and every command comes through here. The
/// screens observe `store` and `isOnScreen`; they hold nothing, and closing
/// one drops nothing.
@Observable
final class SessionOwner {
    static let shared = SessionOwner()

    /// The outing's store: one for the process, back to idle between outings.
    let store = ActiveSessionStore()

    /// Whether the outing's screen is due: from the start, or from the launch
    /// that took an outing back, until its end screen is left.
    private(set) var isOnScreen = false

    /// The outing the watch's session ended (#1552), until the next start:
    /// the home adds it to the day when it is there to see it.
    private(set) var handedOver: SessionRecord?

    @ObservationIgnored
    @Dependency(\.phoneWorkoutSession) private var workoutSession

    @ObservationIgnored
    @Dependency(\.continuousClock) private var clock

    /// The launch's recovery, awaited by a command that arrives meanwhile.
    /// `nil` again when HealthKit could not tell whether an outing runs.
    @ObservationIgnored private var recovery: Task<Bool, Never>?

    /// How long a command waits for the launch's recovery (ADR 0029, D3).
    nonisolated static let recoveryDeadline: Duration = .seconds(10)

    /// Takes back the outing iOS kept running while the app was gone (#729),
    /// once per process. Never prompts.
    ///
    /// When HealthKit cannot tell whether there is one, as it may with the
    /// iPhone locked, nothing is swept nor ended (#1708): the outing may still
    /// be running, and its Live Activity and its journal are its own. The app
    /// asks again when it comes to the front, unless an outing is on screen.
    ///
    /// `sweep` ends the session Live Activities a crash left on the Lock
    /// Screen, and runs only when there was no outing to take back: the one a
    /// recovered outing left there is still its own.
    ///
    /// The finished outings the journal still holds (#1572) are saved after
    /// it, apart: a command that waits for the recovery does not wait for
    /// Santé to take them.
    func recoverAtLaunch(minutesGoal: @escaping () -> Int, sweep: @escaping () async -> Void) {
        guard recovery == nil, !isOnScreen else { return }
        let recovery = Task {
            let answer = await FouleeLog.session.fallback("sortie en cours illisible au lancement") {
                try await self.workoutSession.recover()
            }
            guard let answer else {
                self.recovery = nil
                return false
            }
            if let recovered = answer {
                await self.store.adopt(recovered, minutesGoal: minutesGoal())
                self.isOnScreen = true
            } else {
                await sweep()
            }
            return true
        }
        self.recovery = recovery
        Task {
            guard await recovery.value else { return }
            await self.store.saveKeptOutings()
        }
    }

    /// The home's start: the screen rises on the idle store and starts it.
    func open() {
        handedOver = nil
        putAway()
        isOnScreen = true
    }

    /// The screen is left: after the end, a cancelled start or a start never
    /// made. An outing under way keeps its screen: leaving drops nothing.
    func leave() {
        switch store.state {
        case .active, .paused, .stopping: return
        case .idle, .finished: isOnScreen = false
        }
    }

    /// The watch started a session during the iPhone's outing (#1552): the
    /// outing is stopped and saved before its screen closes. A save Santé
    /// refused keeps the end screen, where « Réessayer » still holds it.
    /// Carried here, so that it happens with no screen mounted too.
    func handOverToWatch() async {
        switch await store.handOverToWatch() {
        case .saved(let session):
            handedOver = session
            leave()
        case .nothingToSave: leave()
        case .kept: break
        }
    }

    /// The screen has closed: the outing it left returns to idle. Not at
    /// `leave()`, as the closing screen still draws its end.
    func screenClosed() {
        putAway()
    }

    /// Back to idle once the outing is over and its screen left; an outing
    /// under way or still shown is never touched.
    private func putAway() {
        guard !isOnScreen else { return }
        switch store.state {
        case .active, .paused, .stopping: return
        case .idle, .finished: store.reset()
        }
    }

    /// Carry out what the wrist asked (issue #342), once the launch has taken
    /// back the outing it may be about. `false` when no outing can obey.
    func perform(_ command: PhoneSessionCommand) async -> Bool {
        await recovered()
        return await store.perform(command)
    }

    /// Waits for the launch's recovery, `recoveryDeadline` at most: a
    /// HealthKit that never answers leaves the command to the store as it
    /// stands, which refuses it when it holds no outing.
    private func recovered() async {
        guard let recovery else { return }
        let clock = clock
        _ = await FouleeLog.session.fallback("reprise de la sortie au lancement") {
            try await Deadline.run({ _ = await recovery.value }, expiringAfter: { try? await clock.sleep(for: Self.recoveryDeadline) })
        }
    }
}

/// « Pause » / « Reprendre » from the Lock Screen, Siri or Raccourcis
/// (#1317), also when that button is what woke the app: the answer waits for
/// the launch's recovery.
extension SessionOwner: PausableOuting {
    func setPaused(_ paused: Bool) async -> OutingPauseOutcome? {
        await recovered()
        return await store.setPaused(paused)
    }
}
