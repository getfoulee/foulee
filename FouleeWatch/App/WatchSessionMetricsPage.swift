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
    /// The sport's board (#1228): every sport but strength, outside a
    /// triathlon's transition.
    private var board: WatchBoard? {
        metrics.triathlon?.stage.isTransition == true ? nil : metrics.board()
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
                } else if board == nil {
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
                } else if let board {
                    // Every sport (#1176, #1228): the sport above, the session
                    // below; the session's clock moves into the board.
                    if let errorMessage { warning(errorMessage) }
                    WatchPaceBoard(metrics: metrics, board: board, kilometre: kilometre.wrappedValue) { kilometre.wrappedValue = nil }
                } else {
                    figures
                }
            }
            .padding(.horizontal, 6)
        }
    }

    /// A strength set's calories and heart rate (#876), under its clock; what
    /// went wrong or the pause first. Every other sport has its board (#1228).
    @ViewBuilder private var figures: some View {
        if let errorMessage {
            warning(errorMessage)
        } else if metrics.isPaused {
            Label("En pause", systemImage: FouleeIcon.pause)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(FouleeColor.pausing)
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
    }
}

extension WatchSessionMetricsPage {
    var body: some View {
        page
            // The sport's colour around the screen (#1177), for a walk or a run.
            .background {
                if board != nil { WatchSportBorder(activity: metrics.activity) }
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
