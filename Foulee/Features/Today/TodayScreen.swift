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
    /// An outing iOS kept running while the app was gone (#729), reopened.
    @State private var recoveredWalk: ActiveSessionStore?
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
    @State private var pickedStart: SessionActivity?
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
    @State private var isShowingWeather = false
    @State private var scrollToHydration = false
    /// Whether the top card is on screen: once it is not, its main button
    /// stays within reach at the bottom (#1210).
    @State private var isHeroVisible = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(UserPreferences.self) private var preferences
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.openURL) private var openURL
    private let scheduler = OutingReminderScheduler()

    /// The app theme, applied to every modal — sheets/covers don't inherit the
    /// root `.preferredColorScheme`, so without this they'd render in the
    /// system appearance and ignore the user's Clair/Sombre choice. `.system`
    /// is resolved to the live system scheme so we never pass `nil` (which
    /// fails to reset an already-dark sheet back to light).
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
                isWalking: $isWalking,
                scheme: preferredScheme
            )
            .fullScreenCover(isPresented: $isWalking, onDismiss: {
                (openedOuting, outingDetail) = (outingDetail, nil)
            }, content: { walkScreen })
            .sheet(
                item: $selectedMetric,
                onDismiss: { Task { await store.refresh() } },
                content: { metric in
                    MetricStatsScreen(metric: metric, dailyGoal: dailyGoal(for: metric)) {
                        selectedMetric = nil
                    }
                    .zoomTransition(from: metric, in: cards)
                    .preferredColorScheme(preferredScheme)
                }
            )
            .sheet(isPresented: $isChoosingSport, onDismiss: startPickedSport) {
                SportPickerSheet(
                    sections: store.sportChoice.sections,
                    current: store.startActivity,
                    canStartOnWatch: mirroredSession.canStartOnWatch,
                    // Choosing only selects (#1120): the home's buttons then
                    // start it on the iPhone or the watch.
                    onChoose: { sport in
                        store.select(sport, preferences: preferences)
                        isChoosingSport = false
                    },
                    // A row's own button starts it (#1307), once the sheet is
                    // gone: a cover cannot rise from a closing sheet.
                    onStart: { sport in
                        pickedStart = sport
                        isChoosingSport = false
                    },
                    onClose: { isChoosingSport = false }
                )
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
            placeholder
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
                    header(snapshot: snapshot)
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
                        .onScrollVisibilityChange(threshold: 0.15) { isHeroVisible = $0 }
                    TodayStatsGrid(snapshot: snapshot, zoom: cards) { selectedMetric = $0 }
                    // The outing most often opened again (#913, #1208).
                    if let last = RecapStore.home.lastOuting {
                        LastOutingCard(outing: last) { openedOuting = .outing(last) }
                    }
                    HydrationHomeCard(preferences: preferences, store: hydration)
                        .id("hydrationCard")
                    RecapHomeCard(
                        goalMinutes: store.minutesGoal,
                        activeDays: preferences.activeDays,
                        todayMinutes: snapshot.minutes,
                        zoom: cards
                    ) { RecapRouter.shared.open($0) }
                    if snapshot.weather.isAvailable {
                        // Guideline 5.2.5: WeatherKit data on screen needs Apple
                        // Weather's attribution on the same screen.
                        WeatherAttributionView()
                    }
                }
                .screenColumn()
                // Room for the last card above the start capsule (#1210).
                .padding(.bottom, 100)
            }
        }
        .overlay(alignment: .bottom) {
            if !isHeroVisible, mirroredSession.session == nil {
                StartCapsule(
                    sport: store.startActivity,
                    canStartOnWatch: mirroredSession.canStartOnWatch,
                    watchStart: mirroredSession.watchStart,
                    onStartOnWatch: { startOnWatch() },
                    onStart: { startWalk() }
                )
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeOut(duration: 0.25), value: isHeroVisible)
        .refreshable { await store.refresh() }
        .modifier(HydrationDeepLinkScroll(proxy: proxy, pending: $scrollToHydration))
        }
    }

    /// The gap between two sections of the home.
    private static let sectionSpacing: CGFloat = 20

    private var placeholder: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
                .tint(FouleeColor.accentMid)
            Text("Connexion à Santé…")
                .font(FouleeFont.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func header(snapshot: TodaySnapshot) -> some View {
        // The streak and the gear under the title at the accessibility sizes:
        // beside it, « Aujourd'hui » was cut to « Aujou… ».
        AdaptiveStack(
            stacked: VStackLayout(alignment: .leading, spacing: 8),
            regular: HStackLayout(alignment: .center, spacing: 12)
        ) {
            VStack(alignment: .leading, spacing: 2) {
                Text(formatted(date: snapshot.date))
                    .font(FouleeFont.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .tracking(1.2)
                Text("Aujourd'hui")
                    .font(FouleeFont.largeTitle)
                    // Shrinks rather than breaking into « Aujourd'-hui » when
                    // the streak beside it runs to three digits, or the text
                    // size is large, on a narrow iPhone.
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // The screen's title, read once with its date.
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            HStack(spacing: 12) {
                // The streak lives in the Bilan, on the month in progress (#445).
                TodayStreakBadge(streak: snapshot.streak, bestStreak: snapshot.bestStreak, limit: snapshot.streakLimit) {
                    RecapRouter.shared.open(.month)
                }
                Button { isShowingSettings = true } label: {
                    Image(systemName: FouleeIcon.settings)
                        .scaledSystemFont(size: 32)
                        .foregroundStyle(FouleeColor.accentMid)
                        .symbolRenderingMode(.hierarchical)
                }
                .buttonStyle(.pressable)
                .accessibilityLabel("Réglages")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func formatted(date: Date) -> String {
        date.dayText.uppercased()
    }

    /// Only steps + minutes have a daily goal to draw on the stats chart.
    private func dailyGoal(for metric: MetricID) -> Double? {
        switch metric {
        case .steps: Double(store.stepsGoal)
        case .minutes: Double(store.minutesGoal)
        case .distance, .calories: nil
        }
    }
}

/// Scrolls the home to the hydration card when a hydration link fires (widget
/// tap, getfoulee.app/hydratation). Handles both orders: URL before the content is
/// mounted (cold launch → `onAppear`) and after (warm open → `onChange`).
private struct HydrationDeepLinkScroll: ViewModifier {
    let proxy: ScrollViewProxy
    @Binding var pending: Bool

    func body(content: Content) -> some View {
        content
            .onAppear(perform: scrollIfPending)
            .onChange(of: pending) { _, _ in scrollIfPending() }
    }

    private func scrollIfPending() {
        guard pending else { return }
        pending = false
        // Slight delay so the freshly mounted scroll content has laid out.
        // No stored handle: a repeat deep link just scrolls to the same card,
        // so a stale fire is harmless and cancellation would be dead weight.
        Task {
            try? await Task.sleep(for: .seconds(0.3))
            withAnimation { proxy.scrollTo("hydrationCard", anchor: .center) }
        }
    }
}

private extension TodayScreen {
    /// Push the active walk sheet. Available from the hero even once today's
    /// goal is met (the card then also offers "Voir le bilan"), so a second
    /// walk can always be started.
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
        isWalking = true
    }

    /// Starts what « Commencer une sortie » asked for (issue #604). A session
    /// already on screen wins.
    func startPendingShortcut() {
        guard let request = sessionStartRouter.take(), !isWalking else { return }
        startWalk(request.activity, donates: false)
    }

    /// A sport « Quel sport ? » started (#1307), where the home's main button would.
    func startPickedSport() {
        guard let sport = pickedStart else { return }
        pickedStart = nil
        guard mirroredSession.canStartOnWatch else { return startWalk(sport) }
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

    /// The session screen, on a fresh store or on one that took back an
    /// outing the app had lost (#729).
    var walkScreen: some View {
        ActiveSessionScreen(
            minutesGoal: store.minutesGoal,
            // Resolved by the store at the tap (#223, #743), reachable from a test.
            activity: startingActivity,
            store: recoveredWalk ?? ActiveSessionStore(),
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
                recoveredWalk = nil
            }
        )
        .preferredColorScheme(preferredScheme)
    }

    func finishWalk(_ session: SessionRecord) {
        isWalking = false
        recoveredWalk = nil
        Task {
            await store.registerFinishedWalk(session)
            review.recordOuting()
        }
    }

    /// Back on the session screen when iOS kept the outing's session running
    /// after the app was killed (#729), rather than on a home that ignores it.
    func reopenRecoveredWalk() async {
        guard !isWalking, let walk = await ActiveSessionStore.recovered(minutesGoal: store.minutesGoal) else { return }
        recoveredWalk = walk
        isWalking = true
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
            garminName: GarminDeviceStore.read().first?.friendlyName,
            onStartOnWatch: { startOnWatch() },
            watchStart: mirroredSession.watchStart,
            sport: store.startActivity,
            onChooseSport: { isChoosingSport = true },
            notificationsEnabled: preferences.notificationsEnabled,
            notificationsDenied: store.notificationsAuthorizationStatus == .denied,
            onStart: { startWalk() },
            onSummary: { RecapRouter.shared.open(.week) },
            onWeatherTap: { isShowingWeather = true },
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
            }
        )
    }
}
