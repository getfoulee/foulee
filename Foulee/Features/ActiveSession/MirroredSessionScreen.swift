import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The outing running on the wrist, as the phone can show it (issue #279).
///
/// **Read-only, and that is not a limitation to apologise for.** The watch owns
/// the session — there is no API that would let the phone measure one and mirror
/// it back — so this screen states what the wrist says and nothing else. Issue
/// #282 adds a stop button; it will still be a remote control, not a second
/// engine. A Garmin outing (ADR 0009, D7) shows the same screen, stop button
/// included.
///
/// **One session screen** (#1590, ADR 0038): it is made of the views the
/// iPhone's own outing draws, on the same night background: the title, the
/// sport, the duration, the figures the sport measures, the route. What
/// differs is what the phone cannot do: no « Annuler » in the first seconds,
/// a « × » that leaves the outing running, and controls that ask the watch.
///
/// **It dates its figures.** HealthKit caches what a mirrored session sends and
/// wakes this app *periodically*, potentially minutes apart, so « en direct »
/// would be a lie for most of an outing. The clock runs (it is derived from a
/// date, so it needs no delivery to advance), while the figures carry the age
/// of the last thing the wrist actually said: the one line this screen adds.
///
/// **It stops believing a silent wrist** (`MirrorSilence`): the clock then
/// stands still, the screen says the watch no longer answers, and « Fermer »
/// takes the place of controls nobody would hear.
struct MirroredSessionScreen: View {
    let store: MirroredSessionStore
    var onDismiss: () -> Void

    /// The app's clock, not the timeline's: the same instant in production,
    /// and the pinned one in a capture run, where the outing's start is seeded
    /// against it.
    @Dependency(\.date) private var date
    /// How long a request waits for the watch's answer (#1419).
    @Dependency(\.continuousClock) private var answerClock

    @State private var isShowingRoute = false
    /// What the watch has not confirmed yet, and whether it is in reach (#1419).
    @State private var commands = MirroredControlState()
    /// Measured, never guessed from the device (#662).
    @State private var layout = LiveSessionLayout(size: LiveSessionLayout.referenceSize)

    private var device: MirroredDevice { store.session?.device ?? .appleWatch }

    var body: some View {
        ZStack {
            Wallpaper()
            VStack(spacing: 0) {
                HStack(spacing: LiveSessionLayout.spacing) {
                    ScrollView {
                        VStack(spacing: 0) {
                            // Clear of the « × » in the corner.
                            LiveSessionHeader(title: title)
                                .padding(.leading, 20)
                                .padding(.trailing, 72)
                            if let activity = store.session?.activity {
                                LiveSportLabel(activity: activity)
                                    .padding(.top, 28)
                            }
                            LiveClock(basis: clockBasis, frozen: store.figures?.elapsed ?? 0, scale: layout.scale)
                            figureStack
                                .padding(.horizontal, 20)
                                .padding(.top, 12)
                        }
                        .screenColumn(gutter: 0)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    // Wider than tall, the route sits beside the figures rather
                    // than under them (#662).
                    if isRouteDrawable && layout.isSideBySide {
                        SessionRouteMap(strokes: routeStrokes, changes: routeChanges)
                            .clipShape(RoundedRectangle(cornerRadius: FouleeRadius.hero, style: .continuous))
                            .padding(.trailing, 20)
                    }
                }
                .onGeometryChange(for: LiveSessionLayout.self) { LiveSessionLayout(size: $0.size) } action: { layout = $0 }
                bottom
                    .padding(.top, 16)
                    .padding(.bottom, 24)
            }
            .padding(.top, 24)
            .padding(.bottom, 16)
        }
        .overlay(alignment: .topTrailing) { SheetCloseButton(action: onDismiss) }
        // Dark while it shows, in every theme, as the iPhone's own outing.
        .preferredColorScheme(.dark)
        .sensoryFeedback(trigger: commands.isLinkLost) { _, lost in lost ? FouleeHaptic.error : nil }
        // Neither notice takes the focus: VoiceOver is told when one appears.
        .onChange(of: commands.isLinkLost) { _, lost in
            if lost { AccessibilityNotification.Announcement(Self.linkLostText).post() }
        }
        .onChange(of: store.isSilent, initial: true) { _, silent in
            if silent { AccessibilityNotification.Announcement(Self.silentText).post() }
        }
        // A batch from the watch: it is in reach, and its pause is the one
        // the buttons show.
        .onChange(of: store.figures) { _, figures in
            guard let figures else { return }
            commands.heard(isPaused: figures.isPaused)
        }
        .sheet(isPresented: $isShowingRoute) {
            // Read inside the sheet, so the map grows with each wake
            // rather than freezing on the route it opened with.
            SessionRouteMapView(strokes: routeStrokes, changes: routeChanges) { isShowingRoute = false }
        }
    }

    /// The iPhone's own title; « Montre injoignable » once the wrist is
    /// silent, when « en cours » is no longer something the phone knows.
    private var title: LocalizedStringResource {
        if store.isSilent { return "Montre injoignable" }
        return LiveSessionHeader.title(
            isOuting: store.session?.activity.sport.descriptor.isOuting == true,
            paused: store.figures?.isPaused == true
        )
    }

    /// The instant the wrist's clock would have read zero: the one figure
    /// that can be honest between two deliveries, as it advances on this
    /// device's own clock. `nil`, a clock standing still, while the outing
    /// is paused (issue #384) or the wrist silent.
    private var clockBasis: Date? {
        guard !store.isSilent else { return nil }
        guard let figures = store.figures else { return store.outingStartedAt }
        return figures.timerBasis
    }

    private var routeStrokes: [RouteLine.Stroke] {
        MirroredRoutePortion.strokes(store.figures?.route ?? [])
    }

    private var routeChanges: [RouteLine.Change] {
        MirroredRoutePortion.changes(store.figures?.route ?? [])
    }

    /// The route the wrist is recording (issue #334), offered only once there
    /// is a line to draw: location refused, or no fix yet, and the map would
    /// be empty.
    private var isRouteDrawable: Bool {
        store.figures?.route.isDrawable == true
    }

    /// The figures the sport measures, their age, then the route. Or an
    /// honest wait: `nil` figures is a real state and not a flash, as
    /// HealthKit may take minutes to deliver the first batch, and zeros
    /// would look measured.
    private var figureStack: some View {
        VStack(spacing: 20) {
            if let snapshot = store.figures {
                let figures = LiveFigures(snapshot: snapshot, device: device)
                LiveMainFigures(figures: figures.main, scale: layout.scale)
                if !figures.secondary.isEmpty {
                    LiveSecondaryFigures(figures: figures.secondary)
                }
                freshness(snapshot)
            } else {
                Text("En attente des chiffres de \(device.name)")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            if isRouteDrawable && !layout.isSideBySide {
                LiveRoutePreview(strokes: routeStrokes, changes: routeChanges) { isShowingRoute = true }
            }
        }
    }

    /// « Il y a 2 min », beside the watch that said it. The line that keeps
    /// this screen from lying, and the only one the iPhone's own outing does
    /// not have.
    private func freshness(_ figures: SessionSnapshot) -> some View {
        TimelineView(.periodic(from: .now, by: 30)) { _ in
            let age = Self.ageText(figures.age(at: date.now))
            Label(age, systemImage: device.icon)
                .font(FouleeFont.caption)
                .foregroundStyle(FouleeColor.secondaryText)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Chiffres de \(device.name)")
                .accessibilityValue(age)
                .accessibilityAddTraits(.isStaticText)
        }
    }

    /// Rounded to the minute past a minute: a second-precise age on figures
    /// that arrive in batches would imply a precision the link does not have.
    ///
    /// Static and internal so the wording is asserted rather than eyeballed:
    /// this is the line that keeps the screen from claiming to be live, and a
    /// `View` body is not somewhere a test can reach.
    static func ageText(_ age: TimeInterval) -> String {
        guard age >= 60 else { return String(localized: "À l'instant") }
        return String(localized: "Il y a \(Int(age / 60)) min")
    }

    /// The controls that command the watch; once it is silent, what
    /// happened and a way out.
    @ViewBuilder
    private var bottom: some View {
        if store.isSilent {
            VStack(spacing: 16) {
                notice(Self.silentText)
                PrimaryButton(title: "Fermer", action: onDismiss)
                    .padding(.horizontal, 20)
            }
        } else {
            if commands.isLinkLost {
                notice(Self.linkLostText)
                    .padding(.bottom, 12)
            }
            controls
        }
    }

    /// The last request never reached the watch: what to do, in its words.
    static var linkLostText: String {
        String(localized: "Ta montre ne répond pas : rapproche-la de ton iPhone ou ouvre Foulée dessus.")
    }

    /// The wrist has been silent past its bound. The outing, if it still
    /// runs, is the watch's: nothing is lost by closing.
    static var silentText: String {
        String(localized: "Ta montre ne répond plus. Si ta séance continue, elle s'enregistre sur ta montre.")
    }

    private func notice(_ text: String) -> some View {
        Label(text, systemImage: FouleeIcon.warning)
            .font(FouleeFont.footnote)
            .foregroundStyle(ReadablePalette.orangeText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
    }

    /// « Arrêter », held, ends the outing on the wrist (issues #282, #1306):
    /// a brushed tap no longer ends a watch's or a Garmin's outing.
    ///
    /// The screen does not close on the stop. It closes when the watch says the
    /// outing is over, because until then it is not: `stop()` still has to fold
    /// the figures and save, and it can fail and offer « Réessayer ». Dismissing
    /// early would claim an outcome the phone has no way of knowing.
    ///
    /// « Pause » or « Reprendre » on the Apple Watch only (#1049): the Garmin
    /// takes no pause from the phone. The label follows the watch's next
    /// snapshot, not the tap: until then it has not paused.
    private var controls: some View {
        LiveSessionControls(pause: pauseControl, onStop: requestStop) {
            guard let isPaused = store.figures?.isPaused else { return }
            requestPause(!isPaused)
        }
    }

    private var pauseControl: LiveSessionControls.PauseControl {
        guard device == .appleWatch else { return .onGarmin }
        guard let isPaused = store.figures?.isPaused else { return .none }
        return .toggle(isPaused: isPaused, isWaiting: commands.isWaiting)
    }

    /// `false` when the request never left the phone, or when the outing still
    /// runs once the watch had time to answer: « Arrêter » answers again.
    private func requestStop() async -> Bool {
        let delivered = await store.requestStop()
        commands.stopSent(delivered: delivered)
        guard delivered else { return false }
        try? await answerClock.sleep(for: MirroredControlState.answerWait)
        return store.session == nil
    }

    private func requestPause(_ pausing: Bool) {
        guard commands.ask(pausing: pausing) else { return }
        Task {
            let delivered = await store.requestPause(pausing)
            commands.sent(delivered: delivered)
            guard delivered else { return }
            try? await answerClock.sleep(for: MirroredControlState.answerWait)
            commands.expire(pausing: pausing)
        }
    }
}
