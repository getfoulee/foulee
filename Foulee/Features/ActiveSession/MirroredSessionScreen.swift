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
/// **It dates its figures.** HealthKit caches what a mirrored session sends and
/// wakes this app *periodically*, potentially minutes apart, so « en direct »
/// would be a lie for most of an outing. The clock runs — it is derived from a
/// date, so it needs no delivery to advance — while the counters carry the age
/// of the last thing the wrist actually said.
///
/// That split is the whole design of this screen: the one number that can be
/// honest in real time is big, and everything that cannot is labelled.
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

    /// Dressed as the phone's own outing (#1306): its background, its title,
    /// its round controls at the bottom and the sheets' round « × ».
    var body: some View {
        ZStack {
            SheetBackground()
            VStack(spacing: 0) {
                HStack(spacing: LiveSessionLayout.spacing) {
                    ScrollView {
                        VStack(spacing: 24) {
                            header
                            clock
                            figures
                            routeButton
                            origin
                        }
                        .screenColumn()
                        .padding(.top, 24)
                        .padding(.bottom, 12)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    // Wider than tall, the route sits beside the figures rather
                    // than behind « Voir le parcours » (#662).
                    if isRouteDrawable && layout.isSideBySide {
                        SessionRouteMap(strokes: routeStrokes, changes: routeChanges)
                            .clipShape(RoundedRectangle(cornerRadius: FouleeRadius.hero, style: .continuous))
                            .padding([.trailing, .top], 20)
                    }
                }
                .onGeometryChange(for: LiveSessionLayout.self) { LiveSessionLayout(size: $0.size) } action: { layout = $0 }
                if commands.isLinkLost {
                    linkLostNotice
                }
                controls
                    .padding(.top, 12)
                    .padding(.bottom, 24)
            }
        }
        .overlay(alignment: .topTrailing) { SheetCloseButton(action: onDismiss) }
        // A batch from the watch: it is in reach, and its pause is the one
        // the buttons show.
        .sensoryFeedback(trigger: commands.isLinkLost) { _, lost in lost ? FouleeHaptic.error : nil }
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

    /// Clear of the « × » in the corner.
    private var header: some View {
        Text(store.session?.activity.sport.descriptor.isOuting == true ? "Sortie en cours" : "Séance en cours")
            .font(FouleeFont.largeTitle)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 52)
    }

    private var routeStrokes: [RouteLine.Stroke] {
        MirroredRoutePortion.strokes(store.figures?.route ?? [])
    }

    private var routeChanges: [RouteLine.Change] {
        MirroredRoutePortion.changes(store.figures?.route ?? [])
    }

    /// The route the wrist is recording (issue #334) — offered only once there
    /// is a line to draw: location refused, or no fix yet, and the button
    /// would open an empty map.
    private var isRouteDrawable: Bool {
        store.figures?.route.isDrawable == true
    }

    @ViewBuilder
    private var routeButton: some View {
        if isRouteDrawable && !layout.isSideBySide {
            Button {
                isShowingRoute = true
            } label: {
                Label("Voir le parcours", systemImage: FouleeIcon.map)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.bordered)
            // The accent is too light for its text (issue #658).
            .tint(ReadablePalette.purpleText)
        }
    }

    /// The one figure that can be honest between two deliveries: derived from
    /// the outing's start date, so it advances on this device's own clock.
    private var clock: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let now = date.now
            VStack(spacing: 4) {
                Text(elapsed(at: now).walkClockText)
                    .scaledNumericFont(size: 56, weight: .semibold)
                Text(store.figures?.isPaused == true ? String(localized: "En pause") : activityLabel)
                    .font(.subheadline)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(
                "\(activityLabel) en cours depuis \(spokenDurationText(seconds: elapsed(at: now)))"
            ))
        }
    }

    private func elapsed(at date: Date) -> TimeInterval {
        // Paused on the wrist: the figures' own clock, which stands still
        // (issue #384).
        if let figures = store.figures, figures.isPaused { return figures.elapsed(at: date) }
        guard let start = store.outingStartedAt else { return 0 }
        return max(0, date.timeIntervalSince(start))
    }

    /// The counters, or an honest wait.
    ///
    /// `nil` figures is a real state and not a flash: HealthKit may take
    /// minutes to deliver the first batch. Zeros would look measured.
    @ViewBuilder
    private var figures: some View {
        if let figures = store.figures {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    tile("\(figures.steps.groupedText())", "pas")
                    tile(figures.distanceKm.kmValue(), "km")
                }
                HStack(spacing: 12) {
                    // The Garmin watch states no calories: a dash, not a
                    // measured zero.
                    tile(device == .garmin ? "—" : "\(figures.activeCalories)", "kcal")
                    heartRateTile(figures)
                }
                // The outing's average, the only pace honest enough to state:
                // over a whole sortie the relative error of a wrist-estimated
                // distance averages out and the duration is exact (issue #298).
                if let pace = figures.averagePaceText {
                    Label(pace, systemImage: FouleeIcon.speed)
                        .font(.subheadline)
                        .monospacedDigit()
                        .accessibilityLabel("Allure moyenne \(figures.averagePaceSpokenText ?? pace)")
                }
                // The wrist's climb and descent, when its barometer measured
                // any (issue #535).
                if let elevation = figures.elevationText {
                    Label(elevation, systemImage: FouleeIcon.climb)
                        .font(.subheadline)
                        .monospacedDigit()
                        .accessibilityLabel(figures.elevationSpokenText ?? elevation)
                }
                freshness(figures)
            }
        } else {
            Text("En attente des chiffres de \(device.name)")
                .font(.footnote)
                .foregroundStyle(FouleeColor.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    /// « Il y a 2 min ». The line that keeps this screen from lying.
    private func freshness(_ figures: SessionSnapshot) -> some View {
        TimelineView(.periodic(from: .now, by: 30)) { _ in
            Text(Self.ageText(figures.age(at: date.now)))
                .font(.caption)
                .foregroundStyle(FouleeColor.secondaryText)
        }
    }

    /// Rounded to the minute past a minute: a second-precise age on figures
    /// that arrive in batches would imply a precision the link does not have.
    ///
    /// Static and internal so the wording is asserted rather than eyeballed —
    /// this is the line that keeps the screen from claiming to be live, and a
    /// `View` body is not somewhere a test can reach.
    private var activityLabel: String {
        store.session?.activity.label ?? String(localized: "Séance")
    }

    static func ageText(_ age: TimeInterval) -> String {
        guard age >= 60 else { return String(localized: "À l'instant") }
        return String(localized: "Il y a \(Int(age / 60)) min")
    }

    private func tile(_ value: String, _ label: LocalizedStringResource) -> some View {
        tile(value, title: String(localized: label), spoken: "\(value) \(String(localized: label))")
    }

    /// The heart rate, and the zone the watch states beside it (#1057).
    /// Spoken in words: VoiceOver spells « bpm » letter by letter.
    private func heartRateTile(_ figures: SessionSnapshot) -> some View {
        tile(
            figures.heartRate.map { "\($0)" } ?? "—",
            title: HeartRateZones.liveUnitText(zone: figures.heartRateZone),
            spoken: spokenHeartRateText(figures.heartRate, zone: figures.heartRateZone)
        )
    }

    private func tile(_ value: String, title: String, spoken: String) -> some View {
        MetricTile(
            title: title,
            value: value,
            icon: nil,
            tint: FouleeColor.secondaryText,
            shape: .compact,
            size: .large,
            speech: .spoken(label: spoken, value: nil)
        )
        .padding(.vertical, 14)
        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: FouleeRadius.inner, style: .continuous))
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
        return !store.isMirroring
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

    /// The last request never reached the watch: what to do, in its words.
    private var linkLostNotice: some View {
        Label("Ta montre ne répond pas : rapproche-la de ton iPhone ou ouvre Foulée dessus.", systemImage: FouleeIcon.warning)
            .font(FouleeFont.footnote)
            .foregroundStyle(ReadablePalette.orangeText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 8)
    }

    /// Says where the session lives, so « pourquoi ça s'arrête depuis ma
    /// montre ? » has an answer on screen rather than in a support thread.
    private var origin: some View {
        Label(device == .garmin ? "Mesurée par ta montre Garmin" : "Mesurée par ton Apple Watch", systemImage: device.icon)
            .font(.footnote)
            .foregroundStyle(FouleeColor.secondaryText)
    }
}
