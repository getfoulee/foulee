import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Live walk screen — chip "EN COURS" + big timer + progress ring with
/// pas/distance/kcal + control row. Renders three distinct presentations
/// depending on `store.state`.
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

    @State private var store: ActiveSessionStore
    @State private var showRoute = false
    /// Measured, never guessed from the device (#662): the phone's layout
    /// until the first measure says otherwise.
    @State private var layout = LiveSessionLayout(size: LiveSessionLayout.referenceSize)
    @State private var isShort = false
    /// The position's notice on screen, before iOS asks (#1314).
    @State private var showsLocationNotice = false
    /// « Continuer » touched under the notice: the start runs again, asking.
    @State private var locationAnnounced = false

    /// The store is a defaulted parameter for the same reason `WatchIdleScreen`
    /// takes its `onStart` from above: built inside the body it is invisible to
    /// a test, and the `.onAppear` start it hides is where the phone turns a
    /// tap into a permanent Santé stamp (issue #224). Handed in, a test drives
    /// the screen that ships and reads what it actually started.
    init(
        minutesGoal: Int,
        activity: SessionActivity,
        store: ActiveSessionStore = ActiveSessionStore(),
        goalDay: FinishedOutingGoal.Day? = nil,
        onDismiss: @escaping (SessionRecord) -> Void,
        onSeeDetail: @escaping (SessionRecord) -> Void = { _ in },
        onCancel: @escaping () -> Void = {}
    ) {
        self.minutesGoal = minutesGoal
        self.activity = activity
        self.goalDay = goalDay
        self.onDismiss = onDismiss
        self.onSeeDetail = onSeeDetail
        self.onCancel = onCancel
        _store = State(wrappedValue: store)
    }

    var body: some View {
        ZStack {
            SheetBackground()
            content
        }
        // Restarted by « Continuer » under the position's notice; cancelled
        // with the screen, so a closed screen starts nothing.
        .task(id: locationAnnounced) { await startSession() }
        .onDisappear { store.reset() }
        .sheet(isPresented: $showRoute) {
            SessionRouteMapView(route: store.route) { showRoute = false }
        }
        // The session's start, pause, resume and end, felt as on the watch (#919).
        .sessionHaptics(phase)
    }

    private var phase: SessionPhase {
        switch store.state {
        case .idle: .idle
        case .active: .running
        case .paused: .paused
        case .stopping, .finished: .ended
        }
    }

    /// What the session in flight is called — « Ta marche » / « Ta course »,
    /// through the same `SessionActivity.sessionTitle` the Live Activity's
    /// Lock Screen row reads (#225).
    ///
    /// The two are under the user's eyes at the same moment, so they say the
    /// same thing rather than « Ta sortie » here and « Ta course » there; a
    /// literal in each would let them drift, which is what happened when #225
    /// moved only the Lock Screen. Read off the session in flight rather than
    /// off what this screen was handed, for the reason
    /// `ActiveSessionStore.liveActivityAttributes` is: the session is what Santé
    /// gets stamped with. « Ta séance » stays for the states where there is no
    /// session to name.
    private var sessionTitle: String {
        switch store.state {
        case .active(let session), .paused(let session), .stopping(let session), .finished(let session):
            session.activity.sessionTitle
        case .idle:
            String(localized: "Ta séance")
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
            // answer (#1003).
            walkBody(session: session, paused: true)
                .disabled(true)
        case .finished(let session):
            finishedBody(session: session)
        }
    }

    private func walkBody(session: SessionRecord, paused: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: LiveSessionLayout.spacing) {
                // Scrolls above the controls once the text is too large for the
                // screen (#597): it used to push the title under the status bar
                // and the controls' labels off the bottom.
                ScrollView {
                    VStack(spacing: 0) {
                        header(session: session, paused: paused)
                        ForEach(store.degradedStates, id: \.self) { state in
                            DegradedBanner(state: state)
                                .padding(.horizontal, 20)
                                .padding(.top, 12)
                        }
                        timer(session: session)
                        // The sport under way, the ring and its figures, the
                        // route in preview (#1211).
                        VStack(spacing: 20) {
                            LiveSportBlock(session: session, recentPace: store.recentPace, lastFixElapsed: store.lastFixElapsed)
                            LiveGoalRing(session: session, goal: dayGoal(session), scale: layout.scale)
                            if !tracksRoute(session) {
                                LiveWatchHint()
                            } else if !layout.isSideBySide {
                                LiveRoutePreview(route: store.route, tint: session.activity.tint) { showRoute = true }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                    }
                    .screenColumn(gutter: 0)
                }
                .scrollBounceBehavior(.basedOnSize)
                // Wider than tall, the route sits beside the figures rather
                // than behind the « Carte » button (#662).
                if layout.isSideBySide, tracksRoute(session) {
                    SessionRouteMap(strokes: SessionRouteMap.strokes(route: store.route))
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .padding(.trailing, 20)
                }
            }
            controls(paused: paused)
                .padding(.bottom, isShort ? 16 : 40)
        }
        // The whole space the walk is given, inside the safe area: on the
        // inner screen the hinge and the camera take their margins from it.
        .onGeometryChange(for: LiveSessionLayout.self) { LiveSessionLayout(size: $0.size) } action: { layout = $0 }
        .padding(.top, isShort ? 36 : 60)
        .padding(.bottom, isShort ? 16 : 56)
        // Measured outside the margins it sets, so it never feeds back.
        .onGeometryChange(for: Bool.self) { $0.size.height < LiveSessionLayout.shortHeight } action: { isShort = $0 }
    }

    private func header(session: SessionRecord, paused: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SessionStatusRow(session: session, paused: paused) {
                await store.cancel()
                onCancel()
            }
            // Names the session's activity (#225) — see `sessionTitle`. No
            // longer tied to a time of day (#222), and the chip above already
            // says whether it is running or paused.
            Text(sessionTitle)
                .font(FouleeFont.largeTitle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
    }

    private func timer(session: SessionRecord) -> some View {
        VStack(spacing: 6) {
            Text(session.elapsed.walkClockText)
                .kerning(-2)
                .scaledNumericFont(size: 86, weight: .ultraLight)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text("Durée")
                .textCase(.uppercase)
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(1.2)
        }
        // « 12:34 » alone is read as a time of day.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Durée")
        .accessibilityValue(spokenDurationText(seconds: session.elapsed))
        .padding(.top, 30)
    }

    /// The day's goal with this outing in it (#1311); the outing alone when
    /// the home had no day to hand over.
    private func dayGoal(_ session: SessionRecord) -> FinishedOutingGoal {
        FinishedOutingGoal(day: goalDay ?? .init(minutes: 0, goal: minutesGoal, streak: 0), outingElapsed: session.elapsed)
    }

    /// An indoor session has no map (#745).
    private func tracksRoute(_ session: SessionRecord) -> Bool {
        session.activity.sport.descriptor.tracksRoute
    }
}

/// The control row. In an extension so the screen's own type body stays
/// inside the length budget.
private extension ActiveSessionScreen {
    func controls(paused: Bool) -> some View {
        LiveSessionControls(isPaused: paused) {
            Task { await store.stop() }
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
    func finishedBody(session: SessionRecord) -> some View {
        FinishedSessionView(
            session: session,
            route: store.route,
            goal: goalDay.map { FinishedOutingGoal(day: $0, outingElapsed: session.elapsed) },
            highlight: store.highlight,
            lastError: store.lastError,
            onSeeDetail: { onSeeDetail(session) },
            onFinish: { onDismiss(session) }
        )
    }
}

private struct ActiveSessionPreview: View {
    init() {
        prepareDependencies {
            $0.healthWorkouts = .previewValue
            $0.healthMetrics = .previewValue
            $0.pedometer = .previewValue
        }
    }
    var body: some View {
        ActiveSessionScreen(minutesGoal: DailyGoals.Defaults.minutes, activity: .walking, onDismiss: { _ in })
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
    func startSession() async {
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
