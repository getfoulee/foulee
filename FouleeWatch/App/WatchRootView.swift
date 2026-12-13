import FouleeDomain
import SwiftUI
import WidgetKit

/// Owns the workout store and routes to home / active / ended screens.
struct WatchRootView: View {
    @State private var store = WatchWorkoutStore()
    @State private var todayStore = WatchTodayStore()
    /// « Autre sport »: the picker is on screen and nothing has started.
    /// Local to the idle route — a session in flight clears it.
    @State private var isChoosingActivity = false
    /// A swim waiting for its pool (#751).
    @State private var swimWaitingForPool: SessionActivity?
    /// A sport chosen with « Intervalles » on, waiting for its plan (#880).
    @State private var intervalsWaitingForPlan: SessionActivity?
    /// The first launch's greeting, before Santé asks for anything (#926).
    @State private var showsWelcome = WatchRootView.needsWelcome()
    /// A free strength session waiting for its first set (#949).
    @State private var strengthWaitingForStart: SessionActivity?
    private let pendingStart = WatchPendingStart.shared
    /// A session that outlived the app, to pick up (issue #554).
    private let recovery = WatchWorkoutRecovery.shared
    /// The phone's session in flight, shown while the wrist records nothing
    /// itself (issue #342).
    private let phoneSession = WatchPhoneSession.shared

    var body: some View {
        Group {
            switch store.state {
            case .idle:
                // Re-read on a timer, not only on a redraw: a phone gone quiet
                // gives the home back without a touch (#1008).
                TimelineView(.periodic(from: .now, by: 10)) { context in
                    if let snapshot = phoneSession.shown(at: context.date) {
                        WatchPhoneSessionPager(
                            snapshot: snapshot,
                            isSending: phoneSession.isSending,
                            errorMessage: phoneSession.errorMessage,
                            onCommand: { command in Task { await phoneSession.send(command) } },
                            onHide: phoneSession.isQuiet(at: context.date) ? { phoneSession.hide() } : nil
                        )
                    } else if showsWelcome {
                        WatchWelcomeView {
                            WatchWelcome.markSeen()
                            showsWelcome = false
                        }
                    } else {
                        idleScreen
                    }
                }
            case .active(let metrics):
                WatchSessionPager(
                    metrics: metrics,
                    today: todayStore,
                    route: store.route,
                    errorMessage: store.lastError,
                    isSaving: store.isSaving,
                    onTogglePause: { store.isPaused ? store.resume() : store.pause() },
                    onNextStage: { store.advanceTriathlon() },
                    strength: WatchStrengthActions(
                        startSet: { store.startSet() },
                        finishSet: { Task { await store.finishSet() } },
                        takeRest: { store.takeRest() },
                        switchExercise: { store.switchExercise(to: $0) },
                        switchToNewExercise: { store.switchToNewExercise(named: $0) },
                        endRest: { store.refreshNow() },
                        chooseRest: { store.chooseRest($0) },
                        library: { store.exerciseLibrary },
                        chooseExercise: { store.chooseExercise($0) },
                        createExercise: { store.createExercise(named: $0) },
                        enterSet: { store.enterSet(reps: $0, loadKilograms: $1) },
                        skipExercise: { store.skipExercise() },
                        addSet: { store.addPlannedSet() },
                        setTarget: { store.setTarget(reps: $0, loadKilograms: $1) }
                    ),
                    interval: WatchIntervalActions(
                        next: { Task { await store.nextIntervalStep() } },
                        refresh: { store.refreshNow() }
                    ),
                    onStop: { Task { await store.stop() } },
                    onDiscard: store.canDiscard ? { Task { await store.discard() } } : nil
                )
            case .ended(let metrics, let saveFailed):
                WatchFinishedView(
                    metrics: metrics,
                    route: WatchRoutePortion.portions(
                        of: store.route.locations,
                        legs: metrics.legs,
                        current: nil
                    ),
                    saveFailed: saveFailed,
                    // The one sentence that explains a failure, shown where the
                    // failure is (issue #256). It used to reach only the home
                    // screen, which `reset()` clears on the way there.
                    errorMessage: store.lastError,
                    endedOnLowBattery: store.endedOnLowBattery,
                    onRetry: { Task { await store.retrySave() } },
                    onDone: { store.reset() }
                )
            }
        }
        .animation(.easeOut(duration: 0.25), value: store.state)
        .animation(.easeOut(duration: 0.25), value: isChoosingActivity)
        .animation(.easeOut(duration: 0.25), value: showsWelcome)
        .fullScreenCover(isPresented: Binding(
            get: { swimWaitingForPool != nil },
            set: { if !$0 { swimWaitingForPool = nil } }
        )) {
            if let swim = swimWaitingForPool {
                WatchPoolLengthView(
                    current: PoolLengthPreference.read(from: WatchSyncStore.sharedDefaults),
                    onStart: { beginSwim(swim, in: $0) },
                    onCancel: { swimWaitingForPool = nil }
                )
            }
        }
        .fullScreenCover(isPresented: Binding(
            get: { intervalsWaitingForPlan != nil },
            set: { if !$0 { intervalsWaitingForPlan = nil } }
        )) {
            if let activity = intervalsWaitingForPlan {
                WatchIntervalPlanView(
                    activity: activity,
                    plan: IntervalPlanPreference.read(for: activity.sport, from: WatchSyncStore.sharedDefaults),
                    onStart: { beginIntervals(activity, plan: $0) },
                    onCancel: { intervalsWaitingForPlan = nil }
                )
            }
        }
        .fullScreenCover(isPresented: Binding(
            get: { strengthWaitingForStart != nil },
            set: { if !$0 { strengthWaitingForStart = nil } }
        )) {
            if let activity = strengthWaitingForStart {
                WatchStrengthStartView(
                    library: store.exerciseLibrary,
                    lastSets: store.lastSets,
                    gyms: store.gyms,
                    gym: store.gym,
                    onChooseGym: { store.chooseGym($0) },
                    onCreate: { store.addExercise(named: $0) },
                    onStart: { beginStrength(activity, opening: $0) },
                    onCancel: { strengthWaitingForStart = nil }
                )
            }
        }
        .task { await WatchWaterBackgroundDelivery.start() }
        // A session that outlived the app first (issue #554): a start the
        // phone asked for must not open a second one beside it. Then a start
        // asked for by the phone (issue #283) or by Siri (#607), drained on
        // appear *and* watched, because both orders happen: the request may
        // have launched this app, or landed while it was already on screen.
        .task {
            await store.recover()
            startIfAsked()
        }
        .onChange(of: recovery.requests) { _, _ in Task { await store.recover() } }
        // The iPhone may send new exercises or gyms mid-session (#1036).
        .onReceive(NotificationCenter.default.publisher(for: .watchSyncReceived)) { _ in
            store.forgetStrengthReferences()
        }
        .onChange(of: pendingStart.activity) { _, _ in startIfAsked() }
        // « Démarrer » on the watch face (#1050): what the home's would start.
        .onOpenURL { url in
            guard WatchStartLink.isStart(url) else { return }
            pendingStart.request(Self.sportChoice().activity)
        }
    }

    /// Never in capture mode, whose boards show the home (issue #239).
    private static func needsWelcome() -> Bool {
        #if DEBUG
        if WatchScreenshotMode.isActive { return false }
        #endif
        return WatchWelcome.isNeeded(healthAnswered: WatchWelcome.healthAnswered)
    }

    /// Home, with nothing in flight here or on the phone.
    private var idleScreen: some View {
        WatchIdleScreen(
            today: todayStore,
            errorMessage: store.lastError,
            isChoosingActivity: isChoosingActivity,
            onStart: { begin($0) },
            onChooseIntervals: { activity in
                isChoosingActivity = false
                intervalsWaitingForPlan = activity
            },
            onChooseRoutine: beginRoutine,
            onChooseSport: { isChoosingActivity = true },
            onCancel: { isChoosingActivity = false }
        )
    }

    /// Start what the phone or Siri asked for, if anything, and if nothing is
    /// running.
    ///
    /// The guard is not politeness: the phone can ask while a session is
    /// already in flight — `startWatchApp` does not know what the wrist is
    /// doing — and starting a second one would strand the first. A phone
    /// outing on the wrist wins too: its mirror stays, as the phone's own
    /// shortcut opens the watch's mirror (#604). The request is taken either
    /// way, so a refused one does not start a session later, on some
    /// unrelated relaunch.
    private func startIfAsked() {
        let activity = pendingStart.take()
        guard case .idle = store.state, phoneSession.shown(at: .now) == nil, let activity else { return }
        // Nobody may be looking at the wrist: a strength session starts free
        // rather than waiting on its first set (#949).
        begin(activity, choosingFirstSet: false)
    }

    /// One place a session begins, whatever chose the sport. It becomes the
    /// one « Démarrer » starts next (#743).
    private func begin(_ activity: SessionActivity, choosingFirstSet: Bool = true) {
        isChoosingActivity = false
        // A swim asks for its pool first (#751).
        guard !activity.sport.descriptor.countsPoolLengths else {
            swimWaitingForPool = activity
            return
        }
        // A free strength session asks for its first set, or starts free (#949).
        guard !choosingFirstSet || !activity.sport.descriptor.capabilities.contains(.sets) else {
            strengthWaitingForStart = activity
            return
        }
        Self.recordStart(of: activity, at: .now)
        Task { await store.start(activity: activity) }
    }

    /// A session with intervals (#880): the plan chosen, kept for the next
    /// one of the sport, starts with the session.
    private func beginIntervals(_ activity: SessionActivity, plan: IntervalPlan) {
        intervalsWaitingForPlan = nil
        IntervalPlanPreference.write(plan, for: activity.sport, to: WatchSyncStore.sharedDefaults)
        Self.recordStart(of: activity, at: .now)
        Task {
            await store.start(activity: activity)
            store.startIntervals(plan)
        }
    }

    /// A routine prepared on the iPhone (#884), guided from the first set.
    private func beginRoutine(_ routine: Routine) {
        isChoosingActivity = false
        Self.recordStart(of: routine.activity, at: .now)
        Task {
            await store.start(activity: routine.activity)
            store.startRoutine(routine)
        }
    }

    /// A free strength session (#949), on the set chosen before it, if any.
    private func beginStrength(_ activity: SessionActivity, opening: StrengthSetDetails?) {
        strengthWaitingForStart = nil
        Self.recordStart(of: activity, at: .now)
        Task {
            await store.start(activity: activity)
            if let opening { store.openStrength(with: opening) }
        }
    }

    /// The swim starts in the pool chosen, which the next one offers first.
    private func beginSwim(_ activity: SessionActivity, in pool: PoolLength) {
        swimWaitingForPool = nil
        PoolLengthPreference.write(pool, to: WatchSyncStore.sharedDefaults)
        Self.recordStart(of: activity, at: .now)
        Task { await store.start(activity: activity, pool: pool) }
    }

    /// What « Démarrer » starts and « Autre sport » lists (issues #223,
    /// #743): the newer of the iPhone's last sport and the watch's own, among
    /// the favourites the phone synced.
    ///
    /// Read at tap time, not at view build: the phone can push a new payload
    /// while this screen sits on the wrist, and the stamp is permanent. A
    /// watch that has never received a payload starts a walk, the app's
    /// historical behaviour, unless it has started something itself.
    ///
    /// Static, internal, and taking the defaults suite rather than reading the
    /// shared one inline: this is the watch's whole half of the phone→wrist
    /// wire, and inside a `View` body nothing could assert it.
    static func sportChoice(
        syncedTo defaults: UserDefaults = WatchSyncStore.sharedDefaults
    ) -> SportChoice.Resolved {
        SportChoice.synced(from: defaults)
    }

    /// Remembers a sport started on the wrist, in the App Group beside the
    /// phone's payload, and sends it to the iPhone so that its « Démarrer »
    /// offers the same sport (#830).
    static func recordStart(
        of activity: SessionActivity,
        at date: Date,
        in defaults: UserDefaults = WatchSyncStore.sharedDefaults,
        sending send: (LastSport) -> Void = LastSportTransfer.send
    ) {
        let last = LastSport(activity, at: date)
        LastSportPreference.write(last, to: defaults)
        send(last)
        // The watch face's « Démarrer » names it now (#1050).
        WidgetCenter.shared.reloadTimelines(ofKind: WatchComplicationKind.start)
    }
}
