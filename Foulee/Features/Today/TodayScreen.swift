import AppIntents
import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import UIKit

/// Pre/post-walk dashboard and the app's home. Content-only: the wallpaper is
/// provided by `HomeView`. Data comes from `TodayStore`, which reads HealthKit
/// through the `healthMetrics` dependency. Settings open from the profile button.
struct TodayScreen: View {
    @State private var store = TodayStore()
    @State private var hydration = HydrationStore()
    @State private var isWalking = false
    /// The outing on the session screen: one started here, or one iOS kept
    /// running while the app was gone (#729), reopened.
    @State private var walk: ActiveSessionStore?
    /// « Voir le détail » at the end of an outing (#1212): opened once the
    /// session screen is gone, as a sheet cannot rise from a closing cover.
    @State private var outingDetail: OutingDetailRequest?
    /// A session's detail in its own sheet (#1312).
    @State private var openedOuting: OutingDetailRequest?
    /// The sport of the session on screen: the last one, a shortcut's (#604)
    /// or the one picked in « Autre sport » (#743).
    @State private var startingActivity = SessionActivity.walking
    @State private var isChoosingSport = false
    /// The sport a row of « Quel sport ? » started (#1307), until its sheet closes.
    @State private var pickedStart: SportPickerAction?
    /// The cards the statistics and the Bilan zoom out of (#918).
    @Namespace private var cards
    private let sessionStartRouter = SessionStartRouter.shared
    /// The wrist's outing, shown instead of ours (issue #279). The store is not
    /// owned here — `FouleeApp` observes it from process launch, because a
    /// mirror can arrive while no UI is mounted at all.
    @State private var isShowingMirroredWalk = false
    private let mirroredSession = MirroredSessionStore.shared
    private let review = ReviewPromptStore.shared
    @State private var isShowingSettings = false
    @State private var selectedMetric: MetricID?
    /// « Voir le bilan » of the minutes (#1316), opened once their sheet is gone.
    @State private var recapAfterStats: RecapPeriod.Kind?
    @State private var isShowingWeather = false
    @State private var scrollToHydration = false
    /// Whether the main button is on screen: once it is not, it stays
    /// within reach at the bottom (#1210).
    @State private var isHeroVisible = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(UserPreferences.self) private var preferences
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.openURL) private var openURL
    private let scheduler = OutingReminderScheduler()

    /// The app theme, applied to every modal: sheets and covers don't inherit
    /// the root's. `.system` resolves to the live scheme, never `nil`, which
    /// fails to reset an already-dark sheet back to light.
    private var preferredScheme: ColorScheme {
        preferences.themeMode.colorScheme ?? systemColorScheme
    }

    var body: some View {
        content
            .task { await store.bootstrap() }
            .task { await reopenRecoveredWalk() }
            .task {
                hydration.startObserving()
                await hydration.refresh()
            }
            .task(id: todayPreferencesKey(preferences)) {
                // Push the user's current goals + walk-window into the
                // store on first appear and whenever they change.
                // `apply` re-derives the snapshot from cached history
                // so the ring, streak and countdown update immediately.
                store.apply(preferences: preferences)
                // Here rather than on appear: a shortcut that cold-launched
                // the app must find the user's mode already applied.
                startPendingShortcut()
            }
            // `.task` runs once; re-query whenever the app returns to the
            // foreground so the dashboard isn't stuck on stale (or zero)
            // values after the user walked and came back.
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    Task { await store.refresh() }
                    Task { await hydration.refresh() }
                }
            }
            // Nobody sees the home under an outing or in the background (#1479).
            .onChange(of: isWalking || scenePhase != .active) { _, paused in
                Task { await store.setObservationPaused(paused) }
            }
            // Today's goal just reached: without a time slot, today's evening
            // reminder moves to next week (#932).
            .onChange(of: store.snapshot?.hasWalkedToday == true) { _, done in
                if done { Task { await scheduler.sync(with: preferences, goalReachedToday: true) } }
            }
            .onChange(of: preferences.hydrationEnabled) { _, enabled in
                // Turning hydration on prompts for Health (water) access.
                if enabled { Task { await hydration.enable() } }
            }
            .overlay(alignment: .top) {
                // A glass or a snooze confirmed; the Hydratation sheet shows
                // its own while it is up.
                HydrationActionToast(
                    isActive: !hydration.isDetailShown,
                    onLogged: { Task { await hydration.refresh() } },
                    onUndo: { await hydration.undo($0) }
                )
            }
            .onChange(of: sessionStartRouter.pending) { _, _ in startPendingShortcut() }
            .onOpenURL { url in
                // A getfoulee.app link or the hydration widget's tap. The home
                // is already the screen the app opens on.
                switch AppLinks.destination(of: url) {
                case .weekRecap: RecapRouter.shared.open(.week)
                case .hydration: scrollToHydration = true
                case .home, nil: break
                }
            }
            .reviewRequest(
                store: review,
                at: store.snapshot.map { ReviewProgress($0, outings: review.outings) },
                isAllowed: store.lastError == nil
            )
            .whatsNewPresentation(
                isAllowed: store.snapshot != nil && !isWalking && !isShowingMirroredWalk,
                colorScheme: preferredScheme
            )
            .mirroredWalkCover(
                store: mirroredSession,
                isPresented: $isShowingMirroredWalk,
                isWalking: isWalking,
                scheme: preferredScheme,
                handOver: { Task { await handWalkOverToWatch() } }
            )
            .fullScreenCover(isPresented: $isWalking, onDismiss: walkScreenClosed, content: { walkScreen })
            .sheet(item: $selectedMetric, onDismiss: statsDismissed, content: statsSheet)
            .sheet(isPresented: $isChoosingSport, onDismiss: startPickedSport) {
                SportPickerSheet(
                    sections: store.sportChoice.sections,
                    current: store.startActivity,
                    canStartOnWatch: mirroredSession.canStartOnWatch,
                    onFinish: finishSportPicker
                )
                .preferredColorScheme(preferredScheme)
            }
            .sheet(isPresented: $isShowingWeather) {
                if let weather = store.snapshot?.weather {
                    WeatherDetailSheet(weather: weather, windowStart: store.walkWindowStart, location: store.weather.locationAccess) {
                        isShowingWeather = false
                    }
                        .preferredColorScheme(preferredScheme)
                }
            }
            .modifier(RecapPresentation(
                goalMinutes: store.minutesGoal,
                activeDays: preferences.activeDays,
                waterGoalML: preferences.hydrationEnabled ? preferences.hydrationGoalML : nil,
                colorScheme: preferredScheme,
                zoom: cards
            ))
            .outingDetailSheet(item: $openedOuting, colorScheme: preferredScheme)
            .sheet(isPresented: $isShowingSettings) {
                SettingsScreen(preferences: preferences) { isShowingSettings = false }
                    .presentationBackground { SheetBackground() }
                    .preferredColorScheme(preferredScheme)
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
                        onWeatherTap: { isShowingWeather = true },
                        onOpenRecap: { RecapRouter.shared.open(.month) },
                        onOpenSettings: { isShowingSettings = true }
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
                    RecapHomeCard(
                        goalMinutes: store.minutesGoal,
                        activeDays: preferences.activeDays,
                        todayMinutes: snapshot.minutes,
                        zoom: cards
                    ) { RecapRouter.shared.open(.week) }
                    if let last = RecapStore.home.lastOuting {
                        LastOutingCard(outing: last) { openedOuting = .outing(last) }
                    }
                    TodayDayFigures(snapshot: snapshot, zoom: cards) { selectedMetric = $0 }
                    HydrationHomeCard(preferences: preferences, store: hydration)
                        .id("hydrationCard")
                    if snapshot.weather.isAvailable {
                        // Guideline 5.2.5: WeatherKit data on screen needs Apple
                        // Weather's attribution on the same screen.
                        WeatherAttributionView()
                    }
                }
                .screenColumn()
                .padding(.bottom, Self.sectionSpacing)
            }
        }
        // An inset rather than an overlay over a fixed margin: it reserves the
        // capsule's real height, which grows with the text size, so the last
        // card and Apple Weather's attribution are never left under it (#1458).
        .safeAreaInset(edge: .bottom, spacing: 0) { startCapsule }
        .animation(.easeOut(duration: 0.25), value: isHeroVisible)
        .refreshable { await store.refresh() }
        .modifier(HydrationDeepLinkScroll(proxy: proxy, pending: $scrollToHydration))
        }
    }

    /// The main button within reach once it has scrolled away (#1210).
    ///
    /// Its place is always reserved: inserting it into the bottom inset
    /// shrank the scroll view's visible area, which put the hero's button
    /// back in view, which removed the capsule again, so it flashed and left
    /// (#1547). The button itself exists only while it shows: left in place
    /// and merely transparent, it stayed a second « Démarrer » for anything
    /// that reads the screen's elements.
    private var startCapsule: some View {
        let shows = !isHeroVisible && mirroredSession.session == nil
        let capsule = StartCapsule(
            sport: store.startActivity,
            canStartOnWatch: mirroredSession.canStartOnWatch,
            watchStart: mirroredSession.watchStart,
            onStartOnWatch: { startOnWatch() },
            onStart: { startWalk() }
        )
        return ZStack {
            capsule.hidden()
            if shows {
                capsule.transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 24)))
            }
        }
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
    func statsSheet(_ metric: MetricID) -> some View {
        MetricStatsScreen(metric: metric, dailyGoal: dailyGoal(for: metric)) { kind in
            recapAfterStats = kind
            selectedMetric = nil
        } onClose: {
            selectedMetric = nil
        }
        .zoomTransition(from: metric, in: cards)
        .preferredColorScheme(preferredScheme)
    }

    /// The home again, and the Bilan the minutes asked for, now that a sheet
    /// can rise.
    func statsDismissed() {
        Task { await store.refresh() }
        if let kind = recapAfterStats { RecapRouter.shared.open(kind) }
        recapAfterStats = nil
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
            isShowingMirroredWalk = true
            return
        }
        startingActivity = store.beginStart(requested: activity, preferences: preferences)
        if donates {
            StartOutingIntent().donate()
        }
        // Capture today's totals now so the post-walk overlay lands on the
        // right baseline (see TodayStore.registerFinishedWalk).
        store.walkWillStart()
        walk = ActiveSessionStore()
        isWalking = true
    }

    /// Starts what « Commencer une sortie » asked for (issue #604). A session
    /// already on screen wins.
    func startPendingShortcut() {
        guard let request = sessionStartRouter.take(), !isWalking else { return }
        startWalk(request.activity, donates: false)
    }

    /// What « Quel sport ? » ended with (#1414). Choosing only selects
    /// (#1120): the home's buttons then start it on the iPhone or the watch.
    /// A row's own button starts it (#1307) once the sheet is gone, as a cover
    /// cannot rise from a closing sheet.
    func finishSportPicker(_ action: SportPickerAction) {
        switch action {
        case .choose(let sport): store.select(sport, preferences: preferences)
        case .start: pickedStart = action
        case .close: break
        }
        isChoosingSport = false
    }

    /// A sport « Quel sport ? » started (#1307), on the device its button
    /// named; on the iPhone if the watch went away meanwhile.
    func startPickedSport() {
        guard case .start(let sport, let onWatch)? = pickedStart else { return }
        pickedStart = nil
        guard onWatch, mirroredSession.canStartOnWatch else { return startWalk(sport) }
        startOnWatch(sport)
    }

    /// The wrist records a better outing (#283), so the phone hands it the
    /// sport the buttons name and the wrist opens the session.
    func startOnWatch(_ requested: SessionActivity? = nil) {
        guard mirroredSession.watchStart != .starting else { return }
        mirroredSession.clearWatchStartFailure()
        let activity = store.beginStart(requested: requested, preferences: preferences)
        Task { await mirroredSession.startOnWatch(activity) }
    }

    /// The session screen, on the store of the outing started here or of the
    /// one the app had lost and took back (#729).
    var walkScreen: some View {
        ActiveSessionScreen(
            minutesGoal: store.minutesGoal,
            // Resolved by the store at the tap (#223, #743), reachable from a test.
            activity: startingActivity,
            store: walk ?? ActiveSessionStore(),
            goalDay: store.walkGoalDay,
            onDismiss: finishWalk,
            // This outing's detail, once Santé has it (#1212, #1312).
            onSeeDetail: { session in
                let end = session.endedAt ?? session.startedAt.addingTimeInterval(session.elapsed)
                outingDetail = .finished(DateInterval(start: session.startedAt, end: max(session.startedAt, end)))
                finishWalk(session)
            },
            // Cancelled in its first seconds (#916): close, register nothing.
            onCancel: {
                isWalking = false
                walk = nil
            },
            // Applied by the screen, which draws the outing under way dark.
            colorScheme: preferredScheme
        )
    }

    func finishWalk(_ session: SessionRecord) {
        isWalking = false
        walk = nil
        Task {
            await store.registerFinishedWalk(session)
            review.recordOuting()
        }
    }

    /// Back on the session screen when iOS kept the outing's session running
    /// after the app was killed (#729), rather than on a home that ignores it.
    func reopenRecoveredWalk() async {
        guard !isWalking, let walk = await ActiveSessionStore.recovered(minutesGoal: store.minutesGoal) else { return }
        self.walk = walk
        isWalking = true
    }

    /// The watch started a session during the phone's outing (#1552): the
    /// outing is stopped and saved before its screen closes. A save Santé
    /// refused keeps the end screen, where « Réessayer » still holds it.
    func handWalkOverToWatch() async {
        switch await walk?.handOverToWatch() {
        case .saved(let session)?:
            finishWalk(session)
        case .nothingToSave?, nil:
            isWalking = false
            walk = nil
        case .kept?:
            break
        }
    }

    /// The session screen is gone: the watch's session takes its place when
    /// the wrist records one (#1552), the outing's detail otherwise (#1212).
    func walkScreenClosed() {
        guard mirroredSession.isMirroring else {
            (openedOuting, outingDetail) = (outingDetail, nil)
            return
        }
        outingDetail = nil
        isShowingMirroredWalk = true
    }
}

extension TodayScreen {
    fileprivate func heroCard(snapshot: TodaySnapshot) -> some View {
        TodayHeroCard(
            snapshot: snapshot,
            completion: DayCompletion(
                goalReached: snapshot.hasWalkedToday,
                workouts: RecapStore.home.monthWorkouts,
                now: snapshot.date
            ),
            mirroring: mirroredSession.session?.device,
            canStartOnWatch: mirroredSession.canStartOnWatch,
            garminName: store.garminName,
            onStartOnWatch: { startOnWatch() },
            watchStart: mirroredSession.watchStart,
            sport: store.startActivity,
            onChooseSport: { isChoosingSport = true },
            notificationsEnabled: preferences.notificationsEnabled,
            notificationsDenied: store.notificationsAuthorizationStatus == .denied,
            onStart: { startWalk() },
            onSnooze: { interval in
                Task { await scheduler.snooze(after: interval) }
            },
            onToggleNotifications: {
                preferences.notificationsEnabled.toggle()
            },
            onOpenNotificationSettings: {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    openURL(url)
                }
            },
            onStartVisibilityChange: { isHeroVisible = $0 },
            zoom: cards,
            onSelectMetric: { selectedMetric = $0 }
        )
    }
}
