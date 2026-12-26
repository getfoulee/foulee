@preconcurrency import ActivityKit
@preconcurrency import BackgroundTasks
import Dependencies
import FouleeDomain
import FouleeLiveActivityModel
import SwiftUI

@main
struct FouleeApp: App {
    /// Background app-refresh task: an extra wake source between Health
    /// background deliveries, so the widgets keep moving all day.
    static let refreshTaskID = "com.eno33.foulee.refresh"

    init() {
        #if DEBUG
        // First statement on purpose, and DEBUG-only: `prepareDependencies`
        // must run before anything resolves a dependency, and a Release build
        // does not compile `ScreenshotMode` at all (issue #235). Without the
        // `-FouleeScreenshotMode` launch argument this is a no-op.
        ScreenshotMode.activateIfRequested()
        #endif
        // Handle hydration reminder action taps ("J'ai bu" / "Rappelle-moi"),
        // including when iOS launches the app in the background to do so.
        HydrationNotificationCenter.shared.configure()
        // BGTaskScheduler throws on double registration, and FouleeApp can be
        // constructed more than once (tests, previews) — register exactly once.
        _ = Self.registerAppRefreshOnce
        _ = Self.startHealthObserversOnce
        _ = Self.startGarminConnectIQOnce
        // With the hidden recorder on (#727), a trace arrives as a file that
        // can wake the app in the background: the session must be active at
        // launch to take it. Off, nothing changes at launch.
        if UserDefaults.standard.bool(forKey: DetectionTrace.recordingSettingKey) { _ = PhoneWatchSync.shared }
        _ = Self.startMirrorObserverOnce
        _ = Self.startSessionOwnerOnce
        _ = Self.recordLaunchOnce
        _ = Self.collectDiagnosticsOnce
    }

    var body: some Scene {
        WindowGroup {
            RootView(
                defaults: Self.preferencesDefaults,
                cloud: Self.preferencesCloud,
                appGroup: LockScreenPrivacy.appGroup
            )
                .onOpenURL(perform: Self.handleGarminDeviceSelection)
        }
    }

    /// Garmin Connect's answer to « Choisir ma montre »: on the scene, since
    /// iOS may relaunch the app to deliver it, onboarding or not.
    private static func handleGarminDeviceSelection(_ url: URL) {
        guard GarminConnectIQConfiguration.isDeviceSelectionResponse(url) else { return }
        @Dependency(\.garminConnectIQ) var garminConnectIQ
        _ = garminConnectIQ.handleDeviceSelection(url)
    }

    /// Where the app reads the user's preferences from — always `.standard`,
    /// except during a screenshot capture, which gets a throwaway suite so it
    /// can seed goals and a theme without touching the real install.
    static var preferencesDefaults: UserDefaults {
        #if DEBUG
        ScreenshotMode.preferencesDefaults ?? .standard
        #else
        .standard
        #endif
    }

    /// Where the preferences follow the user's other iPhones (issue #616):
    /// iCloud's key-value store, except during a screenshot capture, whose
    /// seeded goals must never reach a real account.
    static var preferencesCloud: SettingsKeyValueStore? {
        #if DEBUG
        if ScreenshotMode.preferencesDefaults != nil { return nil }
        #endif
        return NSUbiquitousKeyValueStore.default
    }

    private static let recordLaunchOnce: Void = ReviewPromptStore.shared.recordLaunch()

    // At process start, not on a screen: MetricKit hands over the crashes and
    // hangs of past launches to the subscribers present, background wakes
    // included (#610).
    private static let collectDiagnosticsOnce: Void = DiagnosticsCollector.shared.start()

    private static let registerAppRefreshOnce: Void = {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshTaskID, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else { return }
            FouleeLog.background.notice("rafraîchissement : réveil")
            scheduleAppRefresh() // chain the next wake
            let start = Date.now
            // The pass reloads the widgets whose figures changed, and
            // none for an identical snapshot (#1477). Cancelled, the wait
            // ends at once and the pass is left to its own deadline.
            let work = Task { await HealthWakes.wake(.refresh) }
            // Set the handler before awaiting the result, and complete the
            // task on every path — including expiration — so iOS doesn't
            // penalise future background grants for an un-completed task.
            task.expirationHandler = {
                FouleeLog.background.error("rafraîchissement : temps écoulé, tâche annulée")
                work.cancel()
            }
            Task {
                _ = await work.value
                let success = !work.isCancelled
                let outcome = success ? "succès" : "échec"
                let seconds = Date.now.timeIntervalSince(start)
                FouleeLog.background.notice(
                    "rafraîchissement : \(outcome, privacy: .public) en \(seconds, format: .fixed(precision: 1), privacy: .public) s"
                )
                task.setTaskCompleted(success: success)
            }
        }
    }()

    // The iPhone's outing belongs to the process, not to a screen: iOS can
    // wake a killed app in the background for the Lock Screen's « Pause »,
    // Siri or a command from the watch, and no UI is mounted on that path.
    // The owner takes back the outing iOS kept running (#729) and is where
    // those commands land. Registered after the mirror, so it is asked first.
    //
    // Once-gated: SwiftUI can re-construct FouleeApp mid-walk, and a second
    // sweep would kill the legitimate live activity.
    private static let startSessionOwnerOnce: Void = {
        OutingPauseControl.shared.register(SessionOwner.shared)
        recoverOuting()
    }()

    /// At launch, and again when the app comes to the front: the owner then
    /// asks only if HealthKit could not answer before (#1708).
    static func recoverOuting() {
        SessionOwner.shared.recoverAtLaunch(
            minutesGoal: { PreferencesSnapshot.stored.minutesGoal },
            isWatchRecording: { MirroredSessionStore.shared.isMirroring },
            sweep: endOrphanedWalkActivities
        )
    }

    // Without an outing to take back, any walk Live Activity found at process
    // start is an orphan left by a crash/force-quit: without this it sits on
    // the Lock Screen as "en cours" for hours. Run by the session's owner
    // once it knows there is no outing: a recovered outing keeps its own.
    //
    // An app *update* lands on the same path — this is what bounds how long an
    // activity started by a previous build can survive the change of attributes
    // shape (#225): the first launch of the new binary, foreground or
    // background, ends it. It runs after the extension has had the chance to
    // re-render that activity, so the sweep is the cleanup and the tolerant
    // decode is what has to hold in the window — see
    // SessionActivityAttributes.init(from:).
    private static func endOrphanedWalkActivities() async {
        // A mirror wake is a launch too (#275): the activity it starts is
        // not an orphan.
        let startedHere = MirroredLiveActivity.startedHere.withLock { $0 }
        for activity in Activity<SessionActivityAttributes>.activities where !startedHere.contains(activity.id) {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    // A HealthKit background delivery can relaunch a *terminated* app with no
    // UI mounted, so TodayStore.bootstrap() (Today-tab .task) never runs on
    // that path and the wake would do nothing. Register the observers at
    // process start instead; bootstrap() keeps its own call and the closure's
    // one-shot lock dedupes — whichever runs first wins. Registering before
    // requestAuthorization is fine: unauthorized queries just return nothing,
    // and bootstrap still prompts on the first Today appearance.
    private static let startHealthObserversOnce: Void = {
        @Dependency(\.healthMetrics) var healthMetrics
        // Opened before the observers can fire, so the first outing they
        // announce is one that ended after this version arrived (#529).
        SessionNotifier.prepare()
        Task { await healthMetrics.enableBackgroundDelivery() }
    }()

    // Connect IQ has to be initialized at *process* start, not when a screen
    // appears: the point of the BLE state-restoration identifier is that iOS
    // relaunches the app in the background when the paired Garmin watch has
    // data, and on that path no UI is ever mounted. Re-registering the known
    // devices immediately is what makes the wake useful.
    //
    // Only for someone who chose a Garmin watch (#1485): without one there is
    // nothing to restore, and the SDK's start is main-thread work at every
    // cold launch. « Choisir ma montre » starts it on demand, and the
    // selection's answer registers the devices it brings.
    //
    // Each decoded snapshot then goes to `GarminSnapshotIngestion`, which owns
    // the day-stamped overlay and the merge (#189). None of the day's counters
    // is ever written to HealthKit: Garmin Connect syncs the same day later,
    // and a sample written here would double-count it forever. The one write
    // is a glass noted at the watch (ADR 0009, D8), which only the phone can
    // write and Garmin Connect never syncs (`GarminWaterIngestion`).
    private static let startGarminConnectIQOnce: Void = {
        @Dependency(\.garminConnectIQ) var garminConnectIQ
        @Dependency(\.healthWater) var healthWater
        if !garminConnectIQ.knownDevices().isEmpty {
            garminConnectIQ.initialize()
            garminConnectIQ.startReceiving()
        }
        // Everything the two tasks need is read here, before either starts:
        // a property wrapper sent to one task can't be touched again by the
        // next, the streams and the client can.
        let snapshots = garminConnectIQ.snapshots()
        let waterArrivals = garminConnectIQ.waterArrivals()
        let healthWaterClient = healthWater
        Task { await GarminSnapshotIngestion.run(snapshots) }
        Task { await GarminWaterIngestion.run(waterArrivals, healthWater: healthWaterClient) }
    }()

    // A mirrored workout session (issue #277) arrives through
    // `HKHealthStore.workoutSessionMirroringStartHandler`, and HealthKit can
    // relaunch a *terminated* app to deliver one — on that path no UI is ever
    // mounted, so registering from a screen's `.task` would miss exactly the
    // case the feature exists for. Same reasoning as the Connect IQ line above.
    //
    // Once-gated: `FouleeApp` can be constructed more than once, and a second
    // observer would overwrite the handler slot the first one installed.
    private static let startMirrorObserverOnce: Void = {
        // The Lock Screen's « Pause » reaches the wrist's outing (#1317),
        // also when that button is what woke the app.
        OutingPauseControl.shared.register(MirroredSessionStore.shared)
        Task { @MainActor in
            await MirroredSessionStore.shared.observe { store in
                wristChanged(store)
                await MirroredLiveActivity.shared.reflect(store)
            }
        }
        Task { @MainActor in
            await MirroredSessionStore.shared.observeGarmin { store in
                wristChanged(store)
                await MirroredLiveActivity.shared.reflect(store)
            }
        }
    }()

    /// The wrist started or ended an outing: the home's router shows or
    /// closes its screen, and the iPhone's own outing steps aside (#1552).
    /// Here rather than on the home, as a mirror can arrive while no screen
    /// is mounted.
    private static func wristChanged(_ store: MirroredSessionStore) {
        let owner = SessionOwner.shared
        let handsOver = HomeRouter.shared.wristChanged(
            isMirroring: store.isMirroring,
            isSilent: store.isSilent,
            askedFromHere: store.takeWatchStart,
            isWalking: owner.isOnScreen
        )
        if handsOver { Task { await owner.handOverToWatch() } }
    }

    /// The app came to the front: a wrist gone silent meanwhile is told to
    /// the home and taken off the Lock Screen (#1590).
    static func checkWristSilence() async {
        let store = MirroredSessionStore.shared
        store.checkSilence()
        guard store.isSilent else { return }
        wristChanged(store)
        await MirroredLiveActivity.shared.reflect(store)
    }

    /// Ask iOS for a background refresh in ~2 h. Called when the app goes to
    /// the background; iOS decides the actual timing from usage patterns. This
    /// is only a safety net — HealthKit background delivery (hourly steps,
    /// immediate water/workouts) is the primary wake source — so a wide
    /// interval keeps it from competing with the widgets' own refresh budget.
    static func scheduleAppRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: refreshTaskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 2 * 60 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
            FouleeLog.background.info("rafraîchissement : prochain réveil demandé")
        } catch {
            // Refused on the simulator, or when « Actualisation en arrière-plan »
            // is off: no refresh task will ever run, and this is the only trace.
            FouleeLog.background.error(
                "rafraîchissement : demande refusée : \(error.localizedDescription, privacy: .public)"
            )
        }
    }
}
