import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The page a session opens on: how long, which sport, and the four counters
/// (issue #274). Everything here was on the single screen this replaces —
/// nothing new is measured.
///
/// Still a `ScrollView`, though at default text size on a 40 mm there is now
/// nothing to scroll. The scroll is for the largest Dynamic Type sizes, where
/// the four tiles alone outgrow any wrist; the point of issue #274 is that the
/// *ordinary* reading no longer needs it.
struct WatchSessionMetricsPage: View {
    let metrics: WatchWorkoutMetrics
    /// What went wrong while the outing carried on (issue #290 and after).
    ///
    /// **On this page, not only on the recap.** A split that fails no longer
    /// ends the sortie — which is right — but it can leave it with no session,
    /// so nothing more is measured. The counters simply stop moving, and a
    /// wearer glancing at a frozen screen has no way to tell that from a quiet
    /// stretch. The reason existed in `lastError` and reached nobody, which is
    /// exactly what issue #256 cost two versions to learn.
    var errorMessage: String?
    /// « Suivant » in a triathlon's transition (#754).
    var onNextStage: () -> Void = {}
    /// A strength session's sets and rests (#876).
    var strength = WatchStrengthActions()
    /// An interval plan's « Suivant » and countdown (#880).
    var interval = WatchIntervalActions()
    /// The kilometre just run, shown in place on a walk or a run (#1180).
    var kilometre: Binding<KilometreSplit?> = .constant(nil)

    @State private var isPickingExercise = false
    @State private var isPickingNextExercise = false
    @State private var isEnteringSet = false
    @State private var isSettingTarget = false
    /// « Autre exercice » chose one: its objective comes next (#997).
    @State private var isSettingNextTarget = false

    /// A walk or a run, outside a triathlon's transition (#1176).
    private var showsPaceBoard: Bool {
        metrics.showsPaceBoard && metrics.triathlon?.stage.isTransition != true
    }

    /// A strength phase's action is pinned at the bottom (#1033); the other
    /// sports' pages have none.
    @ViewBuilder private var page: some View {
        if let status = metrics.strength {
            scroll.pinnedAction {
                WatchStrengthPrimaryAction(
                    status: status,
                    isPaused: metrics.isPaused,
                    onStart: strength.startSet,
                    onFinishSet: strength.finishSet,
                    onRest: strength.takeRest
                )
            }
        } else {
            scroll
        }
    }

    private var scroll: some View {
        ScrollView {
            VStack(spacing: 6) {
                if metrics.strength != nil {
                    // The large figure is the set's or the rest's (#994).
                    WatchStrengthSessionClock(metrics: metrics)
                } else if !showsPaceBoard {
                    WatchSessionClock(metrics: metrics, size: 34)
                }

                if let intervals = metrics.intervals {
                    WatchIntervalPanel(status: intervals, onNext: interval.next, onRefresh: interval.refresh)
                }

                if let triathlon = metrics.triathlon, triathlon.stage.isTransition {
                    // A transition measures nothing worth a tile (#754).
                    WatchTriathlonTransition(progress: triathlon, onNext: onNextStage)
                } else if let status = metrics.strength {
                    strengthContent(status)
                } else if showsPaceBoard {
                    // A walk or a run (#1176): the sport above, the session
                    // below; the session's clock moves into the board.
                    if let errorMessage { warning(errorMessage) }
                    WatchPaceBoard(metrics: metrics, kilometre: kilometre.wrappedValue) { kilometre.wrappedValue = nil }
                } else {
                    figures
                }
            }
            .padding(.horizontal, 6)
        }
    }

    @ViewBuilder private var figures: some View {
                if let errorMessage {
                    warning(errorMessage)
                } else if metrics.isPaused {
                    // The clock stands still above: say why, in the line that
                    // otherwise names the sport (issue #384).
                    Label("En pause", systemImage: FouleeIcon.pause)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(FouleeColor.pausing)
                } else if metrics.strength == nil {
                    // A strength set needs no « Renfo » line (#1033).
                    currentActivity
                }

                // Strength, yoga or a rower have no steps, distance or climb
                // (#745): their calories and heart rate are the whole page.
                // A treadmill keeps its steps and distance (#746).
                if metrics.pool != nil {
                    swimFigures
                } else if metrics.activity.sport.descriptor.measuresDistance {
                    HStack(spacing: 10) {
                        leadingFigure
                        metric(
                            value: metrics.distanceKm.kmValue(),
                            label: MetricID.distance.unit,
                            spoken: MetricID.distance.spokenText(metrics.distanceKm),
                            icon: MetricID.distance.glyph,
                            tint: MetricPalette.distance
                        )
                    }
                }
                HStack(spacing: 10) {
                    metric(
                        value: "\(metrics.activeCalories)",
                        label: MetricID.calories.unit,
                        spoken: MetricID.calories.spokenText(Double(metrics.activeCalories)),
                        icon: MetricID.calories.glyph,
                        tint: MetricPalette.calories
                    )
                    metric(
                        value: metrics.heartRate.map { "\($0)" } ?? "—",
                        label: HeartRateZones.liveUnitText(zone: metrics.heartRateZone),
                        spoken: spokenHeartRateText(metrics.heartRate, zone: metrics.heartRateZone),
                        icon: FouleeIcon.heart,
                        tint: MetricPalette.heartRate
                    )
                }
                // A bike sensor's figures (#749), only once one sends them.
                if metrics.power != nil || metrics.cadence != nil {
                    sensorFigures
                }
                // The slopes (#755): the runs, and the descent they add up to.
                if let runs = metrics.runs {
                    HStack(spacing: 10) {
                        metric(
                            value: "\(runs)",
                            label: String(localized: "descentes"),
                            spoken: String(localized: "\(runs) descentes"),
                            icon: FouleeIcon.descent,
                            tint: FouleeColor.success
                        )
                        metric(
                            value: "\(Int(metrics.descentMeters.rounded()))",
                            label: "D− m",
                            spoken: String(localized: "\(Int(metrics.descentMeters.rounded())) mètres de descente"),
                            icon: FouleeIcon.climb,
                            tint: FouleeColor.success
                        )
                    }
                }
    }

    /// The first tile of a sport with a distance: the climb for a hike or a
    /// trail, told by it (#744), the speed for a ride (#749), the pace on
    /// foot (#1019), the steps otherwise.
    @ViewBuilder
    private var leadingFigure: some View {
        if metrics.activity.sport.descriptor.speedDisplay == .per100m {
            // An open-water swim's pace (#752).
            metric(
                value: metrics.recentPaceSecondsPerKm.map {
                    pacePer100mText(secondsPerKm: $0).replacingOccurrences(of: "/100\u{00A0}m", with: "")
                } ?? "—",
                label: "/100 m",
                spoken: metrics.recentPaceSecondsPerKm.map { spokenPacePer100mText(secondsPerKm: $0) }
                    ?? String(localized: "Rythme inconnu"),
                icon: ActivityGlyph.openWaterSwim,
                tint: MetricPalette.distance
            )
        } else if metrics.activity.sport.descriptor.speedDisplay == .speed {
            metric(
                value: metrics.recentPaceSecondsPerKm.map { "\(Int((3_600 / $0).rounded()))" } ?? "—",
                label: "km/h",
                spoken: metrics.recentPaceSecondsPerKm.map { spokenSpeedText(secondsPerKm: $0) }
                    ?? String(localized: "Vitesse inconnue"),
                icon: FouleeIcon.speed,
                tint: MetricPalette.distance
            )
        } else if metrics.activity.sport.descriptor.liveLead == .climb {
            metric(
                value: "\(Int(metrics.climbMeters.rounded())) / \(Int(metrics.descentMeters.rounded()))",
                label: "D+ / D− m",
                spoken: metrics.elevation.spokenText ?? String(localized: "Aucun dénivelé"),
                icon: FouleeIcon.climb,
                tint: FouleeColor.success
            )
        } else if metrics.activity.sport.descriptor.speedDisplay == .pace {
            // A runner's or a walker's main figure (#1019): the steps stay on
            // the legs page and in the kilometre alert.
            metric(
                value: metrics.recentPaceFigure ?? "—",
                label: "/km",
                spoken: metrics.recentPaceSecondsPerKm.map { spokenPaceText(secondsPerKm: $0) }
                    ?? String(localized: "Allure inconnue"),
                icon: FouleeIcon.speed,
                tint: MetricPalette.distance
            )
        } else {
            metric(
                value: metrics.steps.groupedText(),
                label: MetricID.steps.unit,
                spoken: MetricID.steps.spokenText(Double(metrics.steps)),
                icon: MetricID.steps.glyph,
                tint: MetricPalette.steps
            )
        }
    }

    /// What the watch is recording right now, and how much of it there has been
    /// (issue #250).
    ///
    /// Below the clock, never above it, and visibly secondary. The hierarchy is
    /// the design: this screen is read in a fraction of a second while moving,
    /// and two symmetric sets of numbers would leave the reader working out
    /// which is which. The big clock stays the session; this reads as a detail
    /// of it.
    ///
    /// **One line, since issue #299.** It used to carry the sport's three
    /// counters underneath — « 830 pas  0,8 km  48 kcal » — and that line has
    /// been redundant since issue #276 gave the legs a page of their own, which
    /// shows the same breakdown *per leg* and with a pace besides.
    ///
    /// Redundant, and unaffordable: with the capture seed telling the truth
    /// about a split outing, those three counters pushed « bpm » off the bottom
    /// of a 40 mm. The capture sentinel caught it, which is what that sentinel
    /// is for.
    ///
    /// What stays is the line that answers « est-ce que la montre a compris que
    /// je cours ? », and the sport's own elapsed beside it — one line, and the
    /// only thing here the tiles above cannot say.
    private var currentActivity: some View {
        VStack(spacing: 3) {
            // The `Divider()` that used to open this block is gone, and it is
            // the last ~9 pt the 40 mm needed. It was drawing a separation the
            // secondary foreground style already draws — the block reads as a
            // detail of the clock either way, which is all issue #250 asked of
            // it.
            //
            // The figure and the word together: « figure.walk » and
            // « figure.run » are two thin silhouettes at this size, and this is
            // the line that answers « est-ce que la montre a compris que je
            // cours ? ». Interpolated into the text rather than placed beside
            // it so the whole line wraps as one.
            // The figure in its sport's colour (issue #381): the same orange
            // or cyan as the legs, the map and the phone.
            Text("\(activityIcon) \(metrics.activityHeadlineText)")
                .font(.footnote.weight(.semibold))
                .monospacedDigit()

        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(metrics.activitySummaryText)
    }

    private var activityIcon: Text {
        Text(Image(systemName: metrics.activity.icon)).foregroundStyle(metrics.activity.tint)
    }

    /// Two columns at most, and labels kept short. The « pa/s »
    /// of issue #261 came from a row of three sharing the width equally.
    ///
    /// **Two lines, not three.** The icon used to sit on its own line above the
    /// figure, which cost about 15 pt per row — and the first capture of the
    /// paged screen showed why that matters: on a *46 mm*, the roomiest watch
    /// in the set, « kcal » and « bpm » were still cut off the bottom. The
    /// estimate that justified this whole split (~150 pt for the page) was made
    /// on paper and was simply wrong; a `.verticalPage` `TabView` keeps more
    /// room above its content than a plain scroll view does. Measured on the
    /// board, not reasoned about: the icon moved down beside the label, which
    /// buys back the two lines and reads the same while moving.
    ///
    /// **In its metric's colour** (issue #381), like the tiles on the phone and
    /// the watch's own home: the label carries the tint, the figure stays white
    /// so it reads first.
    ///
    /// One VoiceOver element each, the figure with its unit in words.
    /// A swim's lengths and metres, then its strokes and SWOLF (#751).
    private var swimFigures: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                metric(
                    value: "\(metrics.laps)",
                    label: String(localized: "longueurs"),
                    spoken: String(localized: "\(metrics.laps) longueurs"),
                    icon: ActivityGlyph.poolSwim,
                    tint: MetricPalette.distance
                )
                metric(
                    value: "\(Int(metrics.distanceMeters.rounded()))",
                    label: "m",
                    spoken: String(localized: "\(Int(metrics.distanceMeters.rounded())) mètres"),
                    icon: MetricID.distance.glyph,
                    tint: MetricPalette.distance
                )
            }
            HStack(spacing: 10) {
                metric(
                    value: "\(metrics.strokes)",
                    label: String(localized: "mouvements"),
                    spoken: String(localized: "\(metrics.strokes) mouvements de bras"),
                    icon: FouleeIcon.cadence,
                    tint: MetricPalette.steps
                )
                metric(
                    value: metrics.swolf.map { "\($0)" } ?? "—",
                    label: "SWOLF",
                    spoken: metrics.swolf.map { String(localized: "SWOLF \($0)") } ?? String(localized: "SWOLF inconnu"),
                    icon: FouleeIcon.speed,
                    tint: MetricPalette.power
                )
            }
        }
    }

    /// Power and cadence from a bike sensor (#749).
    private var sensorFigures: some View {
        HStack(spacing: 10) {
            metric(
                value: metrics.power.map { "\($0)" } ?? "—",
                label: "W",
                spoken: metrics.power.map { String(localized: "\($0) watts") } ?? String(localized: "Puissance inconnue"),
                icon: FouleeIcon.power,
                tint: MetricPalette.power
            )
            metric(
                value: metrics.cadence.map { "\($0)" } ?? "—",
                label: "tr/min",
                spoken: metrics.cadence.map { String(localized: "\($0) tours par minute") }
                    ?? String(localized: "Cadence inconnue"),
                icon: FouleeIcon.cadence,
                tint: MetricPalette.steps
            )
        }
    }
}

extension WatchSessionMetricsPage {
    var body: some View {
        page
            // The sport's colour around the screen (#1177), for a walk or a run.
            .background {
                if showsPaceBoard { WatchSportBorder(activity: metrics.activity) }
            }
            .sheet(isPresented: $isPickingExercise) {
                NavigationStack {
                    WatchExercisePicker(
                        library: strength.library(),
                        onChoose: { strength.chooseExercise($0); isPickingExercise = false },
                        onCreate: { strength.createExercise($0); isPickingExercise = false }
                    )
                }
            }
            // The objective pushed last time is popped, or the list would open
            // on the previous exercise's objective (#997).
            .sheet(isPresented: $isPickingNextExercise, onDismiss: { isSettingNextTarget = false }, content: {
                // « Autre exercice » (#981), then its objective (#997).
                NavigationStack {
                    WatchExercisePicker(
                        library: strength.library(),
                        onChoose: { id in
                            strength.switchExercise(id)
                            if id == nil { isPickingNextExercise = false } else { isSettingNextTarget = true }
                        },
                        onCreate: { strength.switchToNewExercise($0); isSettingNextTarget = true }
                    )
                    .navigationDestination(isPresented: $isSettingNextTarget) {
                        objective { isPickingNextExercise = false }
                    }
                }
            })
            .sheet(isPresented: $isSettingTarget) {
                NavigationStack { objective { isSettingTarget = false } }
            }
            .sheet(isPresented: $isEnteringSet) {
                if let status = metrics.strength {
                    // « Fait »: the set just done, as entered (#997).
                    WatchSetEntry(
                        reps: status.doneReps,
                        loadKilograms: status.doneLoadKilograms,
                        equipment: status.equipment,
                        emptyWeight: status.emptyWeight
                    ) { reps, load in
                        strength.enterSet(reps, load)
                        isEnteringSet = false
                    }
                }
            }
            // Named for VoiceOver rather than drawn on screen — see the pager's own
            // documentation for why no page here carries a visible header.
            .sessionPage("Séance")
    }

    /// « Objectif » (#997): the reps and load aimed at for the next set.
    @ViewBuilder
    fileprivate func objective(done: @escaping () -> Void) -> some View {
        if let status = metrics.strength {
            WatchSetEntry(
                reps: status.reps,
                loadKilograms: status.loadKilograms,
                equipment: status.equipment,
                emptyWeight: status.emptyWeight,
                title: "Objectif",
                lastTime: status.lastTime,
                confirmTitle: "Prêt"
            ) { reps, load in
                strength.setTarget(reps, load)
                done()
            }
        }
    }

    /// A strength session's page (#876, #994): the set just done or the
    /// rest, the wait for a set, or the set under way with its own clock.
    @ViewBuilder
    fileprivate func strengthContent(_ status: StrengthStatus) -> some View {
        if status.isBetweenSets {
            // The rest measures nothing worth a tile (#876).
            WatchStrengthRest(
                status: status,
                onPickExercise: { isPickingExercise = true },
                onEnterSet: { isEnteringSet = true },
                // The next set: its machine first, then its objective (#997).
                onSetTarget: { isPickingNextExercise = true },
                onOtherExercise: { isPickingNextExercise = true }
            )
        } else if let since = status.setStartedAt {
            WatchStrengthSetClock(since: since)
            figures
            WatchStrengthSetHeading(status: status)
        } else {
            // Waiting for a set: nothing runs, nothing moves (#994).
            WatchStrengthWaiting(
                status: status,
                onChangeExercise: { isPickingNextExercise = true },
                onSetTarget: { isSettingTarget = true }
            )
        }
    }

    fileprivate func metric(value: String, label: String, spoken: String, icon: String, tint: Color) -> some View {
        MetricTile(
            title: label,
            value: value,
            icon: icon,
            tint: tint,
            shape: .compact,
            size: .small,
            speech: .spoken(label: spoken, value: nil)
        )
    }

    /// Takes the activity line's place rather than adding to it: the sport and
    /// the pace are stale the moment measurement stops, so there is nothing to
    /// lose by replacing them and a line of height to gain.
    fileprivate func warning(_ message: String) -> some View {
        Label(message, systemImage: FouleeIcon.warning)
            .font(.caption2)
            .foregroundStyle(FouleeColor.attention)
            .multilineTextAlignment(.center)
    }
}
