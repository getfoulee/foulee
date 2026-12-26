import AppIntents
import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Pre/post-walk dashboard and the app's home. Content-only: the wallpaper is
/// provided by `HomeView`. Data comes from `TodayStore`, which reads HealthKit
/// through the `healthMetrics` dependency. Settings open from the profile button.
struct TodayScreen: View {
    @State private var store = TodayStore()
    @State private var hydration = HydrationStore()
    /// The iPhone's outing, held for the process: one started here, or one
    /// iOS kept running while the app was gone (#729). Its screen is up while
    /// the owner says so.
    private let outing = SessionOwner.shared
    /// Every sheet and full screen of the home, one at a time, and what
    /// waits for the one on screen to close.
    @Bindable private var router = HomeRouter.shared
    /// The sport of the session on screen: the last one, a shortcut's (#604)
    /// or the one picked in « Autre sport » (#743).
    @State private var startingActivity = SessionActivity.walking
    /// The cards the statistics and the Bilan zoom out of (#918).
    @Namespace private var cards
    private let sessionStartRouter = SessionStartRouter.shared
    /// The wrist's outing, shown instead of ours (issue #279). The store is not
    /// owned here — `FouleeApp` observes it from process launch, because a
    /// mirror can arrive while no UI is mounted at all.
    private let mirroredSession = MirroredSessionStore.shared
    private let review = ReviewPromptStore.shared
    @State private var scrollToHydration = false
    /// Whether the main button is on screen: once it is not, it stays
    /// within reach at the bottom (#1210).
    @State private var capsule = StartCapsuleRule()
    /// Where the hero's button starts in the page, `nil` until it is laid out.
    @State private var heroTop: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(UserPreferences.self) private var preferences
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemColorScheme
    @Dependency(\.date) private var date
    @State private var bell = ReminderBell()

    /// The app theme, applied to every modal: sheets and covers don't inherit
    /// the root's. `.system` resolves to the live scheme, never `nil`, which
    /// fails to reset an already-dark sheet back to light.
    private var preferredScheme: ColorScheme {
        preferences.themeMode.colorScheme ?? systemColorScheme
    }

    var body: some View {
        content
            .task { await store.bootstrap() }
            .task {
                hydration.startObserving()
                await hydration.refresh()
            }
            .task(settled: preferences.todayInputs) {
                // Push the user's current goals + walk-window into the
                // store on first appear and whenever they change.
                // `apply` re-derives the snapshot from cached history
                // so the ring, streak and countdown update immediately.
                store.apply(preferences: preferences)
                // Here rather than on appear: a shortcut that cold-launched
                // the app must find the user's mode already applied.
                queueShortcut()
            }
            // `.task` runs once; re-query whenever the app returns to the
            // foreground so the dashboard isn't stuck on stale (or zero)
            // values after the user walked and came back.
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { store.didEnterBackground() }
                if phase == .active {
                    FouleeApp.recoverOuting()
                    Task { await store.refresh() }
                    Task { await hydration.refresh() }
                    Task { await FouleeApp.checkWristSilence() }
                }
            }
            // Left open at midnight, the home would show the day before until
            // Santé received something.
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
                Task { await store.somethingChanged() }
                Task { await hydration.refresh() }
            }
            // Nobody reads the home under a sheet, under a session, the
            // iPhone's or the wrist's, or in the background (#1479, #1583).
            .onChange(of: !router.isHomeFrontmost || scenePhase != .active) { _, paused in
                Task { await store.setObservationPaused(paused) }
            }
            // Today's goal just reached: without a time slot, today's evening
            // reminder moves to next week (#932).
            .onChange(of: store.snapshot?.hasWalkedToday == true) { _, done in
                if done { Task { await bell.goalReached(preferences: preferences) } }
            }
            .onChange(of: preferences.hydrationEnabled) { _, enabled in
                // Turning hydration on prompts for Health (water) access.
                if enabled { Task { await hydration.enable() } }
            }
            .overlay(alignment: .top) {
                // A glass or a snooze confirmed; the Hydratation sheet shows
                // its own while it is up.
                HydrationActionToast(
                    isActive: router.sheet != .hydration,
                    onLogged: { Task { await hydration.refresh() } },
                    onUndo: { await hydration.undo($0) }
                )
            }
            .reminderBell(bell, isFrontmost: router.isHomeFrontmost)
            .onChange(of: sessionStartRouter.pending) { _, _ in queueShortcut() }
            .onChange(of: router.dueStart) { _, _ in startDue() }
            .onChange(of: outing.isOnScreen, initial: true) { _, onScreen in
                router.sessionChanged(onScreen: onScreen)
            }
            // The watch took over while the home was there to see it (#1552).
            .onChange(of: outing.handedOver) { _, session in
                if let session { finishWalk(session) }
            }
            .onOpenURL { url in
                // A getfoulee.app link or the hydration widget's tap. The home
                // is already the screen the app opens on.
                switch AppLinks.destination(of: url) {
                case .weekRecap: router.open(.recap(RecapRequest(kind: .week)))
                case .hydration: scrollToHydration = true
                case .home, nil: break
                }
            }
            .reviewRequest(
                store: review,
                at: store.snapshot.map { ReviewProgress($0, outings: review.outings) },
                isAllowed: store.lastError == nil,
                router: router
            )
            .whatsNewPresentation(isAllowed: store.snapshot != nil && !isWalking && router.cover == nil, router: router)
            .fullScreenCover(item: $router.shownCover, onDismiss: presentationDismissed) { cover in
                coverContent(cover).onAppear { router.appeared() }
            }
            .sheet(item: $router.shownSheet, onDismiss: presentationDismissed) { sheet in
                sheetContent(sheet)
                    .preferredColorScheme(preferredScheme)
                    .shortcutWaitingNotice(router: router)
                    .onAppear { router.appeared() }
            }
    }

    @ViewBuilder
    private var content: some View {
        if let snapshot = store.snapshot {
            loaded(snapshot: snapshot)
        } else {
            // The very first launch, nothing known yet (#1318): the home's
            // outline rather than a lone spinner, as on the watch and the Bilan.
            loaded(snapshot: store.outline)
                .redacted(reason: .placeholder)
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Connexion à Santé…")
        }
    }

    private func loaded(snapshot: TodaySnapshot) -> some View {
        ScrollViewReader { proxy in
        ScrollView {
            FouleeGlassGroup {
                // One margin and one gap for every section, set here rather than
                // repeated on each card — and wider than the 12 pt it was, so the
                // home reads as separate blocks instead of one dense column.
                VStack(spacing: Self.sectionSpacing) {
                    TodayHeader(
                        snapshot: snapshot,
                        locationRefused: store.weather.locationAccess == .denied,
                        onWeatherTap: { router.open(.weather) },
                        onOpenRecap: { router.open(.recap(RecapRequest(kind: .month))) },
                        onOpenSettings: { router.open(.settings) }
                    )
                    .padding(.top, 8)
                    // One card at most. A failed fetch outranks the Garmin hint —
                    // a day can perfectly well hold data *and* a failed fetch, and
                    // only the banner explains why the numbers may be wrong.
                    //
                    // No « Pas encore de données » card any more: it showed every
                    // morning before the first step, said nothing the zeros below
                    // did not, and its « Ouvrir Santé » led nowhere useful —
                    // HealthKit never tells an app its read access was refused, so
                    // the card could not tell that case from an ordinary empty day.
                    if store.lastError != nil {
                        DegradedBanner(state: .healthUnreadable)
                    } else if store.showsGarminSyncHint {
                        // An unsynced Garmin Connect is a gap with a real fix, so
                        // this hint stays.
                        GarminSyncHintCard()
                    }
                    heroCard(snapshot: snapshot)
                    Rectangle()
                        .fill(FouleeColor.hairline)
                        .frame(height: 1)
                        .accessibilityHidden(true)
                    // The week, then the outing most often opened again
                    // (#913, #1208), right under the start (#1415).
                    RecapHomeCard(week: store.week, activeDays: store.activeDays, zoom: cards) {
                        router.open(.recap(RecapRequest(kind: .week)))
                    }
                    if let last = store.lastOuting {
                        LastOutingCard(outing: last) { router.open(.outing(.outing(last))) }
                    }
                    TodayDayFigures(snapshot: snapshot, zoom: cards) { router.open(.stats($0)) }
                    HydrationHomeCard(preferences: preferences, store: hydration) { router.open(.hydration) }
                        .id("hydrationCard")
                    if snapshot.weather.isAvailable {
                        // Guideline 5.2.5: WeatherKit data on screen needs Apple
                        // Weather's attribution on the same screen.
                        WeatherAttributionView()
                    }
                }
                .screenColumn()
                .padding(.bottom, Self.sectionSpacing)
                .coordinateSpace(.named(StartCapsuleRule.page))
            }
        }
        // An inset rather than an overlay over a fixed margin: it reserves the
        // capsule's real height, which grows with the text size, so the last
        // card and Apple Weather's attribution are never left under it (#1458).
        .safeAreaInset(edge: .bottom, spacing: 0) { startCapsule }
        .animation(.easeOut(duration: 0.25), value: capsule.isHeroVisible)
        .startCapsule($capsule, heroTop: heroTop)
        // Everything the home shows: Santé's pass and the water, which has
        // its own store.
        .refreshable {
            async let water: Void = hydration.refresh()
            await store.refresh(everything: true)
            await water
        }
        .modifier(HydrationDeepLinkScroll(proxy: proxy, pending: $scrollToHydration))
        }
    }

    /// The main button within reach once it has scrolled away (#1210).
    ///
    /// Always laid out, only transparent: inserting it into the bottom inset,
    /// or into a stack there, made the scroll view test the hero's button
    /// again, which removed the capsule, so it flashed and left (#1547,
    /// #1662). Out of reach of the finger and of VoiceOver while it does not
    /// show; a UI test still finds it, and asks for the hero's button by its
    /// identifier.
    private var startCapsule: some View {
        let shows = !capsule.isHeroVisible && !mirroredSession.isMirroring
        return StartCapsule(
            sport: store.startActivity,
            canStartOnWatch: mirroredSession.canStartOnWatch,
            watchStart: mirroredSession.watchStart,
            onStartOnWatch: { startOnWatch() },
            onStart: { startWalk() }
        )
        .opacity(shows ? 1 : 0)
        .offset(y: shows || reduceMotion ? 0 : 24)
        .allowsHitTesting(shows)
        .accessibilityHidden(!shows)
    }

    /// The gap between two sections of the home.
    private static let sectionSpacing: CGFloat = 20

    /// Only steps + minutes have a daily goal to draw on the stats chart.
    private func dailyGoal(for metric: MetricID) -> Double? {
        switch metric {
        case .steps: Double(store.stepsGoal)
        case .minutes: Double(store.minutesGoal)
        case .distance, .calories: nil
        }
    }
}

private extension TodayScreen {
    @ViewBuilder
    func sheetContent(_ sheet: HomeSheet) -> some View {
        switch sheet {
        case .stats(let metric):
            // « Voir le bilan » of the minutes (#1316) opens once this
            // sheet is gone.
            MetricStatsScreen(metric: metric, dailyGoal: dailyGoal(for: metric)) { kind in
                router.close(thenOpen: .sheet(.recap(RecapRequest(kind: kind))))
            } onClose: {
                router.close()
            }
            .zoomTransition(from: metric, in: cards)
        case .sportPicker:
            SportPickerSheet(
                sections: store.sportChoice.sections,
                current: store.startActivity,
                canStartOnWatch: mirroredSession.canStartOnWatch,
                onFinish: finishSportPicker
            )
        case .weather:
            if let weather = store.snapshot?.weather {
                WeatherDetailSheet(weather: weather, location: store.weather.locationAccess) { router.close() }
            }
        case .recap(let request):
            RecapScreen(
                kind: request.kind,
                period: request.period(at: date.now),
                outing: request.outing,
                goalMinutes: store.minutesGoal,
                activeDays: preferences.activeDays,
                waterGoalML: preferences.hydrationEnabled ? preferences.hydrationGoalML : nil
            ) { router.close() }
            .zoomTransition(from: RecapHomeCard.zoomID, in: cards)
        case .outing(let request):
            OutingDetailScreen(request: request) { router.close() }
        case .settings:
            SettingsScreen(preferences: preferences) { router.close() }
                .presentationBackground { Wallpaper() }
        case .hydration:
            HydrationScreen(preferences: preferences, store: hydration) { router.close() }
        case .garminStart:
            GarminStartSheet(watchName: store.garminName ?? "") { router.close() }
        case .whatsNew(let release):
            WhatsNewSheet(release: release) { router.close() }
                .presentationBackground { Wallpaper() }
                .onAppear { WhatsNewStore.shared.markSeen() }
        }
    }

    @ViewBuilder
    func coverContent(_ cover: HomeCover) -> some View {
        switch cover {
        case .session:
            walkScreen
        case .mirror:
            MirroredSessionScreen(store: mirroredSession, onDismiss: { router.close() })
        }
    }

    /// A sheet or a full screen is gone, and the router has opened the next
    /// in line: the outing left returns to idle, the statistics leave a home
    /// read again.
    func presentationDismissed() {
        switch router.dismissed() {
        case .cover(.session): outing.screenClosed()
        case .sheet(.stats): Task { await store.refresh() }
        default: break
        }
    }

    /// Push the active walk sheet. Available from the hero even once today's
    /// goal is met, so a second walk can always be started.
    /// Start on the phone — unless the wrist is already recording (issue #279).
    ///
    /// **The watch always wins**, and not by a coin toss: it is the only one of
    /// the two HealthKit lets mirror, so a phone session beside it would be
    /// invisible from there. Two overlapping `HKWorkout` records are also
    /// plainly false, which App Store review has its own wording for.
    ///
    /// Nothing prevented this before the mirror existed — the phone had no way
    /// of knowing.
    ///
    /// - Parameters:
    ///   - activity: a shortcut's or the picker's sport; `nil` for the home
    ///     button, which starts the last one.
    ///   - donates: teach Siri the habit, so « Commencer une sortie » shows up
    ///     in its suggestions and Spotlight (issue #608). A shortcut run is
    ///     donated by the system already.
    func startWalk(_ activity: SessionActivity? = nil, donates: Bool = true) {
        guard !mirroredSession.isMirroring else {
            router.open(.mirror)
            return
        }
        startingActivity = store.beginStart(requested: activity, preferences: preferences)
        if donates {
            StartOutingIntent().donate()
        }
        // Capture today's totals now so the post-walk overlay lands on the
        // right baseline (see TodayStore.registerFinishedWalk).
        store.walkWillStart()
        outing.open()
        router.sessionChanged(onScreen: outing.isOnScreen)
    }

    /// Hands the router what « Commencer une sortie » asked for (issue
    /// #604). A session already on screen wins; under a sheet, the start
    /// waits for it to close, and is dropped if that takes too long.
    func queueShortcut() {
        guard let request = sessionStartRouter.take(), !isWalking else { return }
        router.start(HomeStart(activity: request.activity, isShortcut: true, askedAt: request.askedAt))
        startDue()
    }

    /// Starts the session the router held until the home was free: a
    /// shortcut's, or the one a row of « Quel sport ? » started (#1307), on
    /// the device its button named; on the iPhone if the watch went away
    /// meanwhile. A shortcut run is donated by the system already.
    func startDue() {
        guard let start = router.takeStart() else { return }
        if start.onWatch, mirroredSession.canStartOnWatch {
            startOnWatch(start.activity)
        } else {
            startWalk(start.activity, donates: !start.isShortcut)
        }
        // A start on the watch puts nothing up: the next in line opens.
        router.advance()
    }

    /// What « Quel sport ? » ended with (#1414). Choosing only selects
    /// (#1120): the home's buttons then start it on the iPhone or the watch.
    /// A row's own button starts it (#1307) once the sheet is gone, as a cover
    /// cannot rise from a closing sheet.
    func finishSportPicker(_ action: SportPickerAction) {
        switch action {
        case .choose(let sport):
            store.select(sport, preferences: preferences)
            router.close()
        case .start(let sport, let onWatch):
            router.close(thenStart: HomeStart(activity: sport, onWatch: onWatch, askedAt: date.now))
        case .close:
            router.close()
        }
    }

    /// The wrist records a better outing (#283), so the phone hands it the
    /// sport the buttons name and the wrist opens the session.
    func startOnWatch(_ requested: SessionActivity? = nil) {
        guard mirroredSession.watchStart != .starting else { return }
        mirroredSession.clearWatchStartFailure()
        let activity = store.beginStart(requested: requested, preferences: preferences)
        Task { await mirroredSession.startOnWatch(activity) }
    }

    var isWalking: Bool { outing.isOnScreen }

    /// The session screen, on the owner's store: the outing started here or
    /// the one the app had lost and took back (#729).
    var walkScreen: some View {
        ActiveSessionScreen(
            minutesGoal: store.minutesGoal,
            // Resolved by the store at the tap (#223, #743), reachable from a test.
            activity: startingActivity,
            store: outing.store,
            goalDay: store.walkGoalDay,
            onDismiss: finishWalk,
            // This outing's detail, once Santé has it (#1212, #1312).
            // Opened once this screen is gone, as a sheet cannot rise from a
            // closing cover.
            onSeeDetail: { session in
                let end = session.endedAt ?? session.startedAt.addingTimeInterval(session.elapsed)
                let detail = OutingDetailRequest.finished(DateInterval(start: session.startedAt, end: max(session.startedAt, end)))
                router.open(.outing(detail))
                finishWalk(session)
            },
            // Cancelled in its first seconds (#916): close, register nothing.
            onCancel: { outing.leave() },
            isReadyToStart: outing.isReadyToStart,
            // Applied by the screen, which draws the outing under way dark.
            colorScheme: preferredScheme
        )
    }

    func finishWalk(_ session: SessionRecord) {
        outing.leave()
        Task {
            await store.registerFinishedWalk(session)
            review.recordOuting()
        }
    }
}

extension TodayScreen {
    fileprivate func heroCard(snapshot: TodaySnapshot) -> some View {
        TodayHeroCard(
            state: HeroState(
                snapshot: snapshot,
                completion: DayCompletion(
                    goalReached: snapshot.hasWalkedToday,
                    workouts: store.monthWorkouts,
                    now: snapshot.date
                ),
                mirroring: mirroredSession.announcedDevice,
                canStartOnWatch: mirroredSession.canStartOnWatch,
                garminName: store.garminName,
                watchStart: mirroredSession.watchStart,
                sport: store.startActivity,
                bell: bell.state(for: preferences)
            ),
            zoom: cards,
            onAction: perform
        )
    }

    private func perform(_ action: HeroAction) {
        switch action {
        case .start: startWalk()
        case .startOnWatch: startOnWatch()
        case .chooseSport: router.open(.sportPicker)
        case .showGarminStart: router.open(.garminStart)
        case .bell(let action): Task { await bell.perform(action, preferences: preferences) }
        case .startTopChanged(let top): heroTop = top
        case .selectMetric(let metric): router.open(.stats(metric))
        }
    }
}
