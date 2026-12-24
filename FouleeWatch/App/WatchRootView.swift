import FouleeDesignSystem
import FouleeDomain
import SwiftUI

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
    /// The first launch's greeting, before Santé asks for anything (#926);
    /// `nil` while Santé is asked, once, off the main actor (#1356).
    @State private var showsWelcome: Bool? = WatchRootView.welcomeWithoutHealth()
    /// A free strength session waiting for its first set (#949).
    @State private var strengthWaitingForStart: SessionActivity?
    /// When the phone's session was last checked: the idle route reads it at
    /// this date, moved on only when what it shows would change.
    @State private var phoneCheckedAt = Date.now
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
                if let snapshot = phoneSession.shown(at: phoneCheckedAt) {
                    WatchPhoneSessionPager(
                        snapshot: snapshot,
                        isSending: phoneSession.isSending,
                        errorMessage: phoneSession.errorMessage,
                        onCommand: { command in Task { await phoneSession.send(command) } },
                        onHide: phoneSession.isQuiet(at: phoneCheckedAt) ? { phoneSession.hide() } : nil
                    )
                } else if showsWelcome == true {
                    WatchWelcomeView {
                        WatchWelcome.markSeen()
                        showsWelcome = false
                    }
                } else if showsWelcome == nil {
                    // A new install only, for as long as Santé takes: the
                    // home would raise Santé's sheet before the welcome.
                    ProgressView()
                } else {
                    idleScreen
                }
            case .active(let metrics):
                WatchSessionPager(
                    metrics: metrics,
                    today: todayStore,
                    route: store.route,
                    errorMessage: store.lastError?.message,
                    notice: store.notice,
                    isSaving: store.isSaving,
                    isDiscarding: store.isDiscarding,
                    onTogglePause: { store.isPaused ? store.resume() : store.pause() },
                    onNextStage: { store.advanceTriathlon() },
                    strength: WatchStrengthActions(
                        startSet: { store.startSet() },
                        finishSet: { Task { await store.finishSet() } },
                        takeRest: { store.takeRest() },
                        switchExercise: { store.switchExercise(to: $0) },
                        switchToNewExercise: { store.switchToNewExercise(named: $0) },
                        endRest: { store.endRest() },
                        adjustRest: { store.adjustRest(by: $0) },
                        chooseRest: { store.chooseRest($0) },
                        library: { store.strength.exerciseLibrary },
                        chooseExercise: { store.chooseExercise($0) },
                        createExercise: { store.createExercise(named: $0) },
                        enterSet: { store.enterSet(reps: $0, loadKilograms: $1) },
                        skipExercise: { store.skipExercise() },
                        addSet: { store.addPlannedSet() },
                        setTarget: { store.setTarget(reps: $0, loadKilograms: $1) },
                        resume: { store.resume() }
                    ),
                    interval: WatchIntervalActions(
                        next: { Task { await store.nextIntervalStep() } },
                        refresh: { store.refreshNow() }
                    ),
                    onLock: { store.lockScreen() },
                    onKeepSport: { store.keepSport() },
                    onDetectSport: { store.detectSportAgain() },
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
                    failure: store.lastError,
                    endedOnLowBattery: store.endedOnLowBattery,
                    isRetrying: store.isRetrying,
                    isSaving: store.isSaving,
                    streak: todayStore.streak,
                    streakIsAtLeast: todayStore.streakIsAtLeast,
                    onRetry: { Task { await store.retrySave() } },
                    onDone: { store.reset() }
                )
            }
        }
        // Re-read on a timer, not only on a redraw: a phone gone quiet gives
        // the home back without a touch (#1008). Only the check runs every
        // 10 s; the home is drawn again when its answer changes (#1340).
        .background {
            if store.state == .idle {
                TimelineView(.periodic(from: .now, by: 10)) { context in
                    Color.clear.onChange(of: PhoneSessionCheck(phoneSession, at: context.date), initial: true) {
                        phoneCheckedAt = context.date
                    }
                }
            }
        }
        .motionAnimation(.easeOut(duration: 0.25), value: store.state)
        .motionAnimation(.easeOut(duration: 0.25), value: isChoosingActivity)
        .motionAnimation(.easeOut(duration: 0.25), value: showsWelcome)
        // Every start is felt at once (#1322), wherever it was asked from,
        // and so is a failure, shown above « Démarrer ».
        .sensoryFeedback(.start, trigger: store.isStarting) { _, starting in starting }
        .sensoryFeedback(.error, trigger: store.lastError) { _, error in error != nil && store.state == .idle }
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
                    library: store.strength.exerciseLibrary,
                    lastSets: store.strength.lastSets,
                    gyms: store.strength.gyms,
                    gym: store.strength.gym,
                    onChooseGym: { store.chooseGym($0) },
                    onCreate: { store.strength.addExercise(named: $0) },
                    onStart: { beginStrength(activity, opening: $0) },
                    onCancel: { strengthWaitingForStart = nil }
                )
            }
        }
        .task { await WatchWaterBackgroundDelivery.start() }
        .task {
            guard showsWelcome == nil else { return }
            showsWelcome = await WatchWelcome.isNeeded()
        }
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
            store.strength.forgetReferences()
        }
        // After a recovery under way (#1554): the request is read against the
        // state the recovery leaves.
        .onChange(of: pendingStart.activity) { _, _ in
            Task {
                await store.recoveryEnded()
                startIfAsked()
            }
        }
        // A hydration reminder rings at rest, and only shows mid-outing (#1327).
        .onChange(of: isRecording, initial: true) { _, recording in
            WatchHydrationNotificationCenter.shared.setOutingInProgress(recording)
        }
        // « Démarrer » on the watch face (#1050): what the home's would start.
        .onOpenURL { url in
            guard WatchStartLink.isStart(url) else { return }
            pendingStart.request(Self.sportChoice().activity)
        }
    }

    /// An outing is under way on the wrist.
    private var isRecording: Bool {
        if case .active = store.state { true } else { false }
    }

    /// Never in capture mode, whose boards show the home (issue #239). Only
    /// the stored flag, never Santé: this runs at every init of the view.
    private static func welcomeWithoutHealth() -> Bool? {
        #if DEBUG
        if WatchScreenshotMode.isActive { return false }
        #endif
        return WatchWelcome.known()
    }

    /// Home, with nothing in flight here or on the phone.
    private var idleScreen: some View {
        WatchIdleScreen(
            today: todayStore,
            failure: store.lastError,
            isChoosingActivity: isChoosingActivity,
            isStarting: store.isStarting,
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
    ///
    /// The picker, if open, stays until the start is over (#1322).
    private func begin(_ activity: SessionActivity, choosingFirstSet: Bool = true) {
        // A swim asks for its pool first (#751).
        guard !activity.sport.descriptor.countsPoolLengths else {
            isChoosingActivity = false
            swimWaitingForPool = activity
            return
        }
        // A free strength session asks for its first set, or starts free (#949).
        guard !choosingFirstSet || !activity.sport.descriptor.capabilities.contains(.sets) else {
            isChoosingActivity = false
            strengthWaitingForStart = activity
            return
        }
        startSession(.plain(activity))
    }

    /// Start `request`. The picker, if open, closes once the start is over
    /// (#1322): a failed one gives the home back, its reason above
    /// « Démarrer »; a good one leaves the idle route anyway.
    private func startSession(_ request: WatchStartRequest) {
        Task {
            await store.start(request)
            isChoosingActivity = false
        }
    }

    /// A session with intervals (#880): the plan chosen, kept for the next
    /// one of the sport, starts with the session.
    private func beginIntervals(_ activity: SessionActivity, plan: IntervalPlan) {
        intervalsWaitingForPlan = nil
        IntervalPlanPreference.write(plan, for: activity.sport, to: WatchSyncStore.sharedDefaults)
        startSession(.intervals(activity, plan))
    }

    /// A routine prepared on the iPhone (#884), guided from the first set.
    private func beginRoutine(_ routine: Routine) {
        startSession(.routine(routine))
    }

    /// A free strength session (#949), on the set chosen before it, if any.
    private func beginStrength(_ activity: SessionActivity, opening: StrengthSetDetails?) {
        strengthWaitingForStart = nil
        startSession(.strength(activity, opening: opening))
    }

    /// The swim starts in the pool chosen, which the next one offers first.
    private func beginSwim(_ activity: SessionActivity, in pool: PoolLength) {
        swimWaitingForPool = nil
        PoolLengthPreference.write(pool, to: WatchSyncStore.sharedDefaults)
        startSession(.swim(activity, pool))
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
}

/// What the idle route shows of the phone's session at a date: the session or
/// the home, and « Masquer » or not. The phone's last word counts too, so a
/// late one is judged at the date it was checked, not at an older check.
private struct PhoneSessionCheck: Equatable {
    let sentAt: Date?
    let isShown: Bool
    let isQuiet: Bool

    init(_ session: WatchPhoneSession, at date: Date) {
        sentAt = session.snapshot?.sentAt
        isShown = session.shown(at: date) != nil
        isQuiet = session.isQuiet(at: date)
    }

    // Written out: Periphery takes fields read only by a synthesized `==`
    // for assign-only.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.sentAt == rhs.sentAt && lhs.isShown == rhs.isShown && lhs.isQuiet == rhs.isQuiet
    }
}
