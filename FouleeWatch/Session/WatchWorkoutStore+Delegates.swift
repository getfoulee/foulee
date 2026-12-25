import FouleeDomain
@preconcurrency import HealthKit

/// The two HealthKit delegates the store answers to.
///
/// In their own file because `WatchWorkoutStore.swift` had outgrown the 500
/// lines SwiftLint allows, and these are the part that reads as plumbing: every
/// callback here does one thing — hop to the main actor and hand the work to a
/// method that can be tested without a delegate at all.

extension WatchWorkoutStore: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
        let session = ObjectIdentifier(workoutSession)
        Task { @MainActor [weak self] in
            self?.follow(toState, from: session)
        }
    }

    /// The session is named, not just the error (issue #290).
    ///
    /// Since issue #265 an outing opens one session per leg and the store is
    /// the delegate of every one of them. `HKError.errorAnotherWorkoutSessionStarted`
    /// is delivered to the session that has just been *superseded* — so opening
    /// the next leg makes the previous one fail, by design. Handing that to the
    /// store unattributed is what ended a real sortie on its second switch.
    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didFailWithError error: Error
    ) {
        let message = error.localizedDescription
        let cause = FailureNotice.Cause(error)
        let session = ObjectIdentifier(workoutSession)
        Task { @MainActor [weak self] in
            self?.handleSessionFailure(message, cause: cause, from: session)
        }
    }

    /// A request from the phone (issue #282).
    ///
    /// **An array**, like the phone's side: HealthKit caches and delivers in
    /// batches. Duplicates are harmless — `stop()` guards on `.active`, so the
    /// second one is a no-op.
    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didReceiveDataFromRemoteWorkoutSession data: [Data]
    ) {
        let decoder = JSONDecoder()
        let commands = data.compactMap { try? decoder.decode(MirrorCommand.self, from: $0) }
        guard !commands.isEmpty else { return }
        let session = ObjectIdentifier(workoutSession)
        Task { @MainActor [weak self] in
            for command in commands {
                await self?.handle(command, from: session)
            }
        }
    }
}

extension WatchWorkoutStore {
    /// What HealthKit did to the session on its own (#1010): a pause or a
    /// resume from the watch itself, or an end nothing here asked for. The
    /// store's own calls come back here too, and change nothing, since the
    /// store is already where they put it.
    func follow(_ sessionState: HKWorkoutSessionState, from session: ObjectIdentifier? = nil) {
        FouleeLog.session.notice("séance HealthKit : état \(sessionState.rawValue, privacy: .public)")
        // A closed leg ends when the next one opens; the store's own stop
        // ends the session while it saves.
        guard isCurrentLeg(session: session), legChange == nil, !isEnding, case .active = state else { return }
        switch sessionState {
        case .paused where !isPaused: pause()
        case .running where isPaused: resume()
        case .ended: handleSessionFailure(String(localized: "Séance arrêtée par la montre."), from: session)
        default: break
        }
    }
}

extension WatchWorkoutStore: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder,
        didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        Task { @MainActor [weak self] in
            self?.ingest(builder: workoutBuilder)
        }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {
        // No event-specific UI; ignore.
    }

    /// The wearer's heart-rate zone changed (#1057, watchOS 27): the zones
    /// are the user's own, as Santé configures them. Shown from the next
    /// batch, which comes within seconds; a zone from another builder, a
    /// closed leg or an earlier session, is never shown.
    @available(watchOS 27, *)
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didUpdateWorkoutZone zoneUpdate: HKLiveWorkoutZoneUpdate) {
        guard let group = zoneUpdate.zoneGroup, group.configuration.quantityType == HKQuantityType(.heartRate),
              let current = zoneUpdate.currentZoneDuration?.zone,
              let number = HeartRateZones.number(ofIndex: current.index, among: group.configuration.zones.map(\.index))
        else { return }
        let builder = ObjectIdentifier(workoutBuilder)
        let bands = HeartRateZones.Zone.zones(of: group.configuration)
        Task { @MainActor [weak self] in
            self?.liveZone = LiveHeartRateZone(builder: builder, number: number, bands: bands)
        }
    }
}

/// The heart-rate zone HealthKit last gave a builder (#1057), with the
/// zones' bounds for the live curve (#1178).
struct LiveHeartRateZone {
    let builder: ObjectIdentifier
    let number: Int
    let bands: [HeartRateZones.Zone]
}

/// Automatic walk/run detection during a live session (issue #249).
///
/// In an extension rather than the class body so the state machine above stays
/// the thing you read first, and because none of this is state — the decision
/// is `ActivitySwitchDetector`'s, the stream is `WatchActivityDetection`'s, and
/// what is left here is only the translation into HealthKit's two calls.
extension WatchWorkoutStore {
    /// Start classifying. **Records nothing into the session** — see
    /// `applySwitch`.
    /// Read the session's own counters as a second, much faster opinion on
    /// what the wearer is doing (issue #267).
    ///
    /// CoreMotion takes around thirty seconds to change its mind — its
    /// smoothing is its purpose. Cadence and speed change within one window,
    /// and they cost nothing new: these are the counters already driving the
    /// screen. Both feed the same detector, so nothing about the decision
    /// depends on which noticed first.
    ///
    /// Only for a sport that reads the motion, or while a trace records what
    /// the detection hears (#1043): no CoreMotion stream at the gym.
    func beginActivityDetection(from activity: SessionActivity) {
        let now = date.now
        // A triathlon's screen names the discipline of its stage (`enter`),
        // never the sport the leg records.
        if triathlon == nil { gait.show(activity) }
        guard activity.sport.descriptor.readsMotion || traces.isOn() else { return detection.stop() }
        detection.start(from: activity, at: now) { [weak self] confirmed in
            self?.applySwitch(confirmed)
        }
    }

    /// Note the change on screen at once, and queue the recording.
    ///
    /// **The two halves move at different speeds on purpose.** Renaming cannot
    /// fail and cannot be wrong for long — the next reading corrects it. Cutting
    /// the outing in two writes a permanent workout into Santé, so it waits
    /// until the new sport has held for `GaitTracking.minimumLegDuration`, counted from
    /// `confirmed.confirmedAt`, the moment it was decided (issue #331).
    ///
    /// Waiting costs no accuracy: the split carries `confirmed.date`, the
    /// instant the sport actually changed, and both HealthKit calls accept a
    /// past date.
    ///
    /// A hike or a trail ignores it (#744): one sport from start to finish,
    /// whatever the pace on the climbs. Detection still runs for the cadence
    /// and the hidden trace recorder. So does a sport the wearer kept (#1329).
    func applySwitch(_ confirmed: ActivitySwitchDetector.Switch) {
        // Back to what the leg is already recording: whatever was queued is
        // moot, and no workout was created — which is the whole point of
        // waiting. Not while a change of sport is being written: the leg is
        // about to record another sport, and `splitIfDue` settles it then.
        guard case .active = state,
              gait.detected(confirmed, recording: leg.activity, isChangingLeg: legChange != nil)
        else { return }
        refreshActivityTotals(at: date.now)
    }
}
