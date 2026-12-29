import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The outing under way (#1418): its title, the sport, the duration in large,
/// two figures, the goal and the route, over the control row. Renders three
/// distinct presentations depending on `store.state`.
struct ActiveSessionScreen: View {
    let minutesGoal: Int
    /// What Santé will record this session as (issue #223): the sport the
    /// user started (#743).
    ///
    /// Resolved by `TodayStore`, not here: a `View` body is out of reach of the
    /// test process, and this is the value the stamp is made of.
    let activity: SessionActivity
    var onDismiss: (SessionRecord) -> Void
    /// The day as the home showed it at the start (#1212), for the goal card.
    let goalDay: FinishedOutingGoal.Day?
    /// « Voir le détail »: the Bilan on this outing (#1212).
    var onSeeDetail: (SessionRecord) -> Void
    /// Cancelled in its first seconds (#916). Distinct from `onDismiss`, which
    /// carries a finished session for the home to overlay: there is none here.
    var onCancel: () -> Void
    /// Waits for the outing the launch may take back (#1709), and says
    /// whether this screen still has one to start.
    let isReadyToStart: () async -> Bool
    /// The app's theme, for the end screen and the position's notice: the
    /// outing under way is always drawn on the night (#1418).
    let colorScheme: ColorScheme?

    /// The outing, held by `SessionOwner`: the screen draws it and sends it
    /// the taps, and closing the screen changes nothing in it.
    let store: ActiveSessionStore
    @State private var showRoute = false
    /// Measured, never guessed from the device (#662): the phone's layout
    /// until the first measure says otherwise.
    @State private var layout = LiveSessionLayout(size: LiveSessionLayout.referenceSize)
    @State private var isShort = false
    /// The position's notice on screen, before iOS asks (#1314).
    @State private var showsLocationNotice = false
    /// « Continuer » touched under the notice: the start runs again, asking.
    @State private var locationAnnounced = false

    init(
        minutesGoal: Int,
        activity: SessionActivity,
        store: ActiveSessionStore,
        goalDay: FinishedOutingGoal.Day? = nil,
        onDismiss: @escaping (SessionRecord) -> Void,
        onSeeDetail: @escaping (SessionRecord) -> Void = { _ in },
        onCancel: @escaping () -> Void = {},
        isReadyToStart: @escaping () async -> Bool = { true },
        colorScheme: ColorScheme? = nil
    ) {
        self.minutesGoal = minutesGoal
        self.activity = activity
        self.goalDay = goalDay
        self.onDismiss = onDismiss
        self.onSeeDetail = onSeeDetail
        self.onCancel = onCancel
        self.isReadyToStart = isReadyToStart
        self.colorScheme = colorScheme
        self.store = store
    }

    var body: some View {
        ZStack {
            Wallpaper()
            content
        }
        // Restarted by « Continuer » under the position's notice; cancelled
        // with the screen, so a closed screen starts nothing.
        .task(id: locationAnnounced) { await startSession() }
        .sheet(isPresented: $showRoute) {
            LiveRouteReader(store: store) { route in
                SessionRouteMapView(route: route, tint: liveTint) { showRoute = false }
            }
        }
        // The session's start, pause, resume and end, felt as on the watch (#919).
        .sessionHaptics(phase)
        // Dark while it runs, in every theme, as the maquettes draw it: the
        // status bar turns light with it.
        .preferredColorScheme(isLive ? .dark : colorScheme)
    }

    /// The outing's own screen, before the end and past the position's notice.
    private var isLive: Bool {
        switch store.state {
        case .idle: !showsLocationNotice
        case .active, .paused, .stopping: true
        case .finished: false
        }
    }

    private var phase: SessionPhase {
        switch store.state {
        case .idle: .idle
        case .active: .running
        case .paused: .paused
        case .stopping, .finished: .ended
        }
    }

    @ViewBuilder
    private var content: some View {
        switch store.state {
        case .idle where showsLocationNotice:
            LocationNoticeView(onContinue: { locationAnnounced = true }, onCancel: onCancel)
        case .idle:
            // The instant before `.task` starts the session: its screen at
            // 00:00 already, not a spinner (#919).
            walkBody(session: SessionRecord(startedAt: .now, activity: activity), paused: false)
        case .active(let session):
            walkBody(session: session, paused: false)
        case .paused(let session):
            walkBody(session: session, paused: true)
        case .stopping(let session):
            // The figures stay while Santé saves, the commands no longer
            // answer (#1003), and the title says so rather than « En pause »
            // (#1448).
            walkBody(session: session, paused: true, stopping: true)
                .disabled(true)
        case .finished(let session):
            finishedBody(session: session)
        }
    }

    private func walkBody(session: SessionRecord, paused: Bool, stopping: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: LiveSessionLayout.spacing) {
                // Scrolls above the controls once the text is too large for the
                // screen (#597): it used to push the title under the status bar
                // and the controls' labels off the bottom.
                ScrollView {
                    VStack(spacing: 0) {
                        LiveSessionHeader(session: session, paused: paused, stopping: stopping) {
                            await store.cancel()
                            onCancel()
                        }
                        .padding(.horizontal, 20)
                        ForEach(store.degradedStates, id: \.self) { state in
                            DegradedBanner(state: state)
                                .padding(.horizontal, 20)
                                .padding(.top, 12)
                        }
                        // The sport, the duration, its two figures and the
                        // goal, in that order of size (#1418).
                        LiveSportLabel(activity: session.activity)
                            .padding(.top, isShort ? 16 : 28)
                        LiveClock(basis: store.clockBasis, frozen: session.elapsed, scale: layout.scale)
                        figureStack(session: session)
                            .padding(.horizontal, 20)
                            .padding(.top, 12)
                    }
                    .screenColumn(gutter: 0)
                }
                .scrollBounceBehavior(.basedOnSize)
                // Wider than tall, the route sits beside the figures rather
                // than behind the « Carte » button (#662).
                if layout.isSideBySide, tracksRoute(session) {
                    LiveRouteReader(store: store) { route in
                        SessionRouteMap(strokes: SessionRouteMap.strokes(route: route, tint: session.activity.tint))
                    }
                        .clipShape(RoundedRectangle(cornerRadius: FouleeRadius.hero, style: .continuous))
                        .padding(.trailing, 20)
                }
            }
            controls(paused: paused, stopping: stopping)
                .padding(.top, 16)
                .padding(.bottom, isShort ? 8 : 24)
        }
        // The whole space the walk is given, inside the safe area: on the
        // inner screen the hinge and the camera take their margins from it.
        .onGeometryChange(for: LiveSessionLayout.self) { LiveSessionLayout(size: $0.size) } action: { layout = $0 }
        .padding(.top, isShort ? 12 : 24)
        .padding(.bottom, isShort ? 8 : 16)
        // Measured outside the margins it sets, so it never feeds back.
        .onGeometryChange(for: Bool.self) { $0.size.height < LiveSessionLayout.shortHeight } action: { isShort = $0 }
    }

    /// The two figures, the goal, the others, then the route or the watch's hint.
    private func figureStack(session: SessionRecord) -> some View {
        let figures = LiveFigures(
            session: session,
            recentPace: store.recentPace,
            lastFixElapsed: store.lastFixElapsed,
            heartRate: store.heartRate,
            stride: store.stride
        )
        return VStack(spacing: 20) {
            LiveMainFigures(figures: figures.main, scale: layout.scale)
            LiveGoalStatus(goal: dayGoal(session))
            if !figures.secondary.isEmpty {
                LiveSecondaryFigures(figures: figures.secondary)
            }
            if !tracksRoute(session) {
                LiveWatchHint()
            } else if !layout.isSideBySide {
                LiveRouteReader(store: store) { route in
                    LiveRoutePreview(strokes: SessionRouteMap.strokes(route: route, tint: session.activity.tint)) { showRoute = true }
                }
            }
        }
    }

    /// The day's goal with this outing in it (#1311); the outing alone when
    /// the home had no day to hand over. Past midnight, the new day's.
    private func dayGoal(_ session: SessionRecord) -> FinishedOutingGoal {
        FinishedOutingGoal(
            day: goalDay ?? .init(minutes: 0, goal: minutesGoal, streak: 0),
            outingElapsed: session.elapsed,
            from: session.startedAt,
            to: session.endedAt ?? store.date.now
        )
    }

    /// An indoor session has no map (#745).
    private func tracksRoute(_ session: SessionRecord) -> Bool {
        session.activity.sport.descriptor.tracksRoute
    }
}

/// The control row. In an extension so the screen's own type body stays
/// inside the length budget.
private extension ActiveSessionScreen {
    func controls(paused: Bool, stopping: Bool) -> some View {
        // The label follows the store's state, which a Siri or Lock Screen
        // pause changes too (#1317): the row always shows the confirmed one.
        // Stopping, there is nothing left to pause (#1448).
        LiveSessionControls(pause: stopping ? .none : .toggle(isPaused: paused)) {
            // `stop()` acts once (#1003): the row is disabled while it saves.
            await store.stop()
            return true
        } onTogglePause: {
            if paused {
                store.resume()
            } else {
                Task { await store.pause() }
            }
        }
    }
}

/// The end-of-session presentation. In an extension so the screen's own
/// type body stays inside the length budget — and it reads as one piece:
/// nothing here decides anything, it draws a session that is already over.
private extension ActiveSessionScreen {
    /// The colour of the sport under way, for the whole map as for its
    /// preview: the session's own, which an outing taken back at launch
    /// brings with it.
    var liveTint: Color {
        switch store.state {
        case .idle: activity.tint
        case .active(let session), .paused(let session), .stopping(let session), .finished(let session):
            session.activity.tint
        }
    }

    func finishedBody(session: SessionRecord) -> some View {
        FinishedSessionView(
            session: session,
            route: store.route,
            goal: goalDay.map { _ in dayGoal(session) },
            highlight: store.highlight,
            lastError: store.lastError,
            isSaving: store.isSaving,
            onSeeDetail: { onSeeDetail(session) },
            onRetry: { Task { await store.retrySave() } },
            onFinish: { onDismiss(session) }
        )
    }
}

private struct ActiveSessionPreview: View {
    private let store: ActiveSessionStore

    init() {
        prepareDependencies {
            $0.healthWorkouts = .previewValue
            $0.healthMetrics = .previewValue
            $0.pedometer = .previewValue
        }
        store = ActiveSessionStore()
    }
    var body: some View {
        ActiveSessionScreen(minutesGoal: DailyGoals.Defaults.minutes, activity: .walking, store: store, onDismiss: { _ in })
    }
}

#Preview("Active") { ActiveSessionPreview() }

extension ActiveSessionScreen {
    /// Starts the session once the permission sheets are answered (#1082); a
    /// screen closed meanwhile starts nothing. Named and internal because a test
    /// never runs `.task`: inlined, the sport could be dropped unseen (#223).
    ///
    /// The clock starts at the tap (#1314): every sheet is asked at the
    /// onboarding but the position, which waits for « Continuer » under its
    /// notice at the first outing that draws a route.
    ///
    /// An outing already there (taken back at launch, or shown again by a
    /// rebuilt screen) is not started again, and nothing is asked for it.
    func startSession() async {
        guard await isReadyToStart(), case .idle = store.state else { return }
        if !locationAnnounced, await store.needsLocationNotice(for: activity) {
            showsLocationNotice = true
            return
        }
        await store.askPermissions(for: activity)
        guard !Task.isCancelled else { return }
        showsLocationNotice = false
        store.start(minutesGoal: minutesGoal, minutesBefore: goalDay?.minutes ?? 0, activity: activity)
    }
}
