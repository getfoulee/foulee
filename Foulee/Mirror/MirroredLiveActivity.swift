// Same as `ActiveSessionStore` and `FouleeApp`: `Activity` predates Sendable
// annotations, and this type only ever touches it from the main actor.
@preconcurrency import ActivityKit
import FouleeDomain
import FouleeLiveActivityModel
import Foundation
import os
import UIKit

/// The outing running on the wrist, on the iPhone's Lock Screen (issue #275),
/// an Apple Watch's or a Garmin's (ADR 0009, D7).
///
/// For a Garmin outing the request comes on a Bluetooth wake, not a mirror
/// one, and nothing says iOS grants it there: if refused, the activity starts
/// at the first state that finds the app in the foreground, and is updated by
/// each one after it.
///
/// ActivityKit's documentation says `Activity.request` fails outside the
/// foreground; Apple's WWDC23 session on mirroring says HealthKit gives the app
/// ten seconds to start one from a mirror wake. The WWDC session wins: on a
/// real wrist and a closed iPhone app (TestFlight 1.52.0), the activity
/// appears. Every branch still logs, with the app state at the moment of
/// asking:
///
/// ```sh
/// log stream --predicate 'subsystem == "com.eno33.foulee" AND category == "live-activity"' --info
/// ```
///
/// Either outcome leaves the app as it was: a refused request is logged and
/// the in-app mirror screen (#279) carries on alone.
final class MirroredLiveActivity {
    static let shared = MirroredLiveActivity()

    private var activity: Activity<SessionActivityAttributes>?

    /// Activities this process started. The orphan sweep at launch
    /// (`FouleeApp.endOrphanedWalkActivities`) must leave them alone: a
    /// mirror wake *is* a launch, and the sweep would otherwise end the very
    /// activity this wake just started.
    nonisolated static let startedHere = OSAllocatedUnfairLock<Set<String>>(initialState: [])

    /// Bring the Lock Screen in line with what the store now knows.
    func reflect(_ store: MirroredSessionStore) async {
        guard let session = store.session else {
            await end()
            return
        }
        // A wrist gone silent (#1590): the app in front says no outing is
        // running, so the Lock Screen stops saying one is. Behind, the
        // activity is left to its stale date: ending it there would need a
        // new request at the wrist's next word, which iOS may refuse.
        guard !store.isSilent else {
            if UIApplication.shared.applicationState == .active { await end() }
            return
        }
        let state = Self.state(
            figures: store.figures,
            outingStartedAt: store.outingStartedAt ?? session.startedAt,
            device: session.device
        )
        // A relaunch between two wakes loses the reference, not the activity:
        // take the one already on the Lock Screen rather than ask for a second.
        if activity == nil { activity = Self.mirroredActivities().first }
        if let activity {
            await activity.update(ActivityContent(state: state, staleDate: Self.staleDate(for: state)))
        } else {
            start(with: state, offersPause: session.device != .garmin)
        }
    }

    /// What the Lock Screen draws, from the wrist's last figures — zeros
    /// until the first batch, with the clock already running from the
    /// outing's start.
    ///
    /// `timerBasis` is the outing's own start rather than « now minus
    /// elapsed »: the wrist already pushes that start back by every pause, and
    /// the system runs the clock from it between two wakes.
    ///
    /// A Garmin watch states no calories, nor any climb while it runs: none
    /// are drawn.
    nonisolated static func state(
        figures: SessionSnapshot?,
        outingStartedAt: Date,
        device: MirroredDevice = .appleWatch
    ) -> SessionActivityState {
        guard let figures else {
            return SessionActivityState(
                timerBasis: outingStartedAt, pausedAt: nil, elapsed: 0,
                steps: 0, distanceKm: 0, activeCalories: 0
            )
        }
        return SessionActivityState(
            timerBasis: figures.outingStartedAt,
            pausedAt: figures.isPaused ? figures.sentAt : nil,
            elapsed: figures.elapsed(at: figures.sentAt),
            steps: figures.steps,
            distanceKm: figures.distanceKm,
            activeCalories: device == .garmin ? nil : figures.activeCalories,
            climbMeters: device == .garmin ? nil : figures.climbMeters,
            descentMeters: device == .garmin ? nil : figures.descentMeters
        )
    }

    /// `offersPause`: an Apple Watch takes « Pause » from the Lock Screen,
    /// a Garmin does not (#1317).
    private func start(with state: SessionActivityState, offersPause: Bool) {
        let appState = Self.describe(UIApplication.shared.applicationState)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            FouleeLog.liveActivity.notice("miroir : Live Activities désactivées dans Réglages (app \(appState, privacy: .public))")
            return
        }
        // No sport in the attributes: they are fixed for the activity's life,
        // and a mirrored outing can switch from walk to run mid-way (#265).
        // « Ta sortie » stays true; a named sport would go stale at the first
        // switch.
        var attributes = SessionActivityAttributes(
            goalMinutes: PreferencesSnapshot.stored.minutesGoal,
            activity: nil,
            hidesFiguresWhenLocked: LockScreenPrivacy.hidesFigures(in: LockScreenPrivacy.appGroup)
        )
        attributes.offersPause = offersPause
        do {
            let started = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: Self.staleDate(for: state)),
                pushType: nil
            )
            let id = started.id
            _ = Self.startedHere.withLock { $0.insert(id) }
            activity = started
            FouleeLog.liveActivity.notice("miroir : Live Activity démarrée (app \(appState, privacy: .public))")
        } catch {
            FouleeLog.liveActivity.error(
                "miroir : Activity.request refusé (app \(appState, privacy: .public)) : \(error.localizedDescription, privacy: .public)"
            )
        }
    }

    /// Every mirrored activity, not only the one this process holds: iOS may
    /// have relaunched the app since it started (issue #436).
    ///
    /// `.immediate`, like every other end in the app. `.default` keeps an ended
    /// activity on the Lock Screen for up to four hours, which reads as an
    /// outing that never stopped.
    private func end() async {
        activity = nil
        let mirrored = Self.mirroredActivities()
        guard !mirrored.isEmpty else { return }
        for activity in mirrored {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        FouleeLog.liveActivity.notice("miroir : Live Activity terminée")
    }

    /// The activities this type starts: no sport in their attributes, where
    /// the phone's own walk always names one (`ActiveSessionStore`).
    private static func mirroredActivities() -> [Activity<SessionActivityAttributes>] {
        Activity<SessionActivityAttributes>.activities.filter { $0.attributes.activity == nil }
    }

    /// Past this the activity is stale and draws itself as such
    /// (`SessionLiveActivity`): the bound past which the app itself takes
    /// the wrist for silent (`MirrorSilence`). `nil` for a paused outing,
    /// whose figures are frozen by nature and whose « Reprendre » has to
    /// stay.
    nonisolated static func staleDate(for state: SessionActivityState, now: Date = .now) -> Date? {
        state.isPaused ? nil : now.addingTimeInterval(MirrorSilence.bound)
    }

    /// The fact #275 is about: was the app in the foreground when it asked?
    private static func describe(_ state: UIApplication.State) -> String {
        switch state {
        case .active: "au premier plan"
        case .inactive: "inactive"
        case .background: "en arrière-plan"
        @unknown default: "état inconnu"
        }
    }
}
