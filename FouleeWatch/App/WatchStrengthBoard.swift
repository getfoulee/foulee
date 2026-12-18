import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// A strength session's « Séance » page (#1229, maquette
/// `docs/design/seance-montre`, « Renfo »), in the shape every sport's page
/// has: a header and two figures at the top, the session on one line, the
/// zones below. The course does not change: the wait, the set, the rest, the
/// sheets and the routines (#994, #997), and « Commencer la série » or
/// « Série terminée » pinned below (#1033).
///
/// The rest counts down in white: on the watch, red means the heart rate.
/// During it, the curve says how far the heart rate has come down since the
/// set ended.
struct WatchStrengthBoard: View {
    let metrics: WatchWorkoutMetrics
    let status: StrengthStatus
    /// « Changer d'exercice » while waiting (#994).
    var onChangeExercise: () -> Void = {}
    /// The objective, tapped to change it (#997).
    var onSetTarget: () -> Void = {}
    /// « Choisir l'exercice »: names the set just done (#878).
    var onPickExercise: () -> Void = {}
    /// « fait ✎ »: the reps and load of the set just done (#877).
    var onEnterSet: () -> Void = {}
    /// The next set's exercise and objective, during a rest (#997).
    var onNextTarget: () -> Void = {}
    /// « Autre exercice », once a free session's set is done (#981).
    var onOtherExercise: () -> Void = {}
    /// « −15 s » / « +15 s » during a rest (#1362).
    var onAdjustRest: (TimeInterval) -> Void = { _ in }
    /// « Passer » during a rest (#1362).
    var onSkipRest: () -> Void = {}

    private var board: StrengthBoard { status.board() }
    private var tint: Color { SessionActivity.strength.tint }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            header
            HStack(alignment: .firstTextBaseline) {
                leading
                Spacer(minLength: 4)
                trailing
            }
            // A 40 mm keeps the figures and the curve, so the page fits above
            // the pinned button and still swipes to the next one.
            if let lastTime = board.lastTime, !WatchBoardSize.isCompact {
                Text(lastTime)
                    .scaledSystemFont(size: WatchBoardSize.caption + 1)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Divider()
            session
            WatchHeartRateCurve(
                readings: metrics.heartRateTrace,
                bands: metrics.heartRateZoneBands,
                zone: metrics.heartRateZone,
                recovery: metrics.restRecovery
            )
            .padding(.top, 2)
            controls
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// « RENFO · SÉRIE 3/4 », « SÉRIE 3 · SQUAT », « REPOS ».
    private var header: some View {
        Text(metrics.isPaused ? String(localized: "En pause") : board.header)
            .foregroundStyle(metrics.isPaused ? FouleeColor.pausing : tint)
            .scaledSystemFont(size: WatchBoardSize.caption, weight: .semibold)
            .textCase(.uppercase)
            .tracking(0.6)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityAddTraits(.isHeader)
    }

    /// The exercise, the set's clock in the sport's colour, or the rest's
    /// countdown in white.
    private var leading: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                switch board.phase {
                case .waiting, .choice:
                    Text(board.exercise ?? "")
                        .accessibilityLabel(Text(board.exercise ?? ""))
                case .set(let since):
                    Text(timerInterval: since...since.addingTimeInterval(WatchWorkoutMetrics.clockSpan), countsDown: false)
                        .foregroundStyle(tint)
                        .accessibilityLabel(Text("Durée de la série"))
                        .accessibilityValue(spokenDurationText(seconds: Date.now.timeIntervalSince(since)))
                case .rest(let until):
                    Text(timerInterval: Date.now...max(Date.now, until), countsDown: true)
                        .accessibilityLabel(Text("Repos restant"))
                        .accessibilityValue(spokenDurationText(seconds: until.timeIntervalSinceNow))
                }
            }
            .scaledNumericFont(size: WatchBoardSize.sportFigure, weight: .semibold)
            .lineLimit(1)
            .minimumScaleFactor(0.45)
            Text(board.leadingCaption)
                .scaledSystemFont(size: WatchBoardSize.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// The objective, or the set done: a tap changes it.
    private var trailing: some View {
        Button(action: trailingAction) {
            VStack(alignment: .trailing, spacing: 0) {
                Text(board.target)
                    .scaledNumericFont(size: WatchBoardSize.sportFigure * 0.8, weight: .semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                HStack(spacing: 2) {
                    Text(board.targetCaption)
                    if isEditable {
                        Image(systemName: FouleeIcon.edit)
                            .accessibilityHidden(true)
                    }
                }
                .scaledSystemFont(size: WatchBoardSize.caption)
                .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .disabled(!isEditable)
        .accessibilityElement(children: .combine)
    }

    /// The set done is always editable (#997); the objective, outside a
    /// routine, which sets its own.
    private var isEditable: Bool {
        switch board.phase {
        case .rest, .choice: true
        case .waiting, .set: status.planned == nil
        }
    }

    private func trailingAction() {
        switch board.phase {
        case .rest, .choice: onEnterSet()
        case .waiting, .set: onSetTarget()
        }
    }

    /// « SÉANCE », then the duration, the calories and the heart rate on one
    /// line.
    private var session: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !WatchBoardSize.isCompact {
                Text("Séance")
                    .scaledSystemFont(size: WatchBoardSize.caption, weight: .semibold)
                    .textCase(.uppercase)
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                WatchSessionClock(metrics: metrics, size: WatchBoardSize.sessionFigure)
                Spacer(minLength: 2)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(metrics.activeCalories)")
                        .scaledNumericFont(size: WatchBoardSize.sessionFigure, weight: .semibold)
                    Text(MetricID.calories.unit)
                        .scaledSystemFont(size: WatchBoardSize.caption + 1, weight: .semibold)
                        .foregroundStyle(MetricPalette.calories)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(MetricID.calories.spokenText(Double(metrics.activeCalories)))
                Spacer(minLength: 2)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    WatchBeatingHeart(bpm: metrics.heartRate)
                        .scaledSystemFont(size: WatchBoardSize.caption + 2)
                    Text(metrics.heartRate.map { "\($0)" } ?? "—")
                        .scaledNumericFont(size: WatchBoardSize.sessionFigure, weight: .semibold)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spokenHeartRateText(metrics.heartRate, zone: metrics.heartRateZone))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
    }

    /// What the course offered before and still does (#878, #981, #994, #997).
    @ViewBuilder private var controls: some View {
        switch board.phase {
        case .waiting:
            if status.planned == nil {
                Button("Changer d'exercice", systemImage: FouleeIcon.swap, action: onChangeExercise)
                    .accessibilityHint(Text("Choisis l'exercice de la série à venir"))
            }
        case .set:
            EmptyView()
        case .rest, .choice:
            if case .rest = board.phase {
                WatchRestAdjuster(onAdjust: onAdjustRest, onSkip: onSkipRest)
            }
            if status.exerciseName == nil, status.planned == nil {
                Button("Nommer la série", action: onPickExercise)
                    .accessibilityHint(Text("Choisis l'exercice de la série que tu viens de faire"))
            }
            if status.awaitsChoice {
                Button("Changer d'exercice", systemImage: FouleeIcon.swap, action: onOtherExercise)
                    .accessibilityHint(Text("Choisis l'exercice suivant, sans repos"))
            } else if status.planned == nil {
                Button(action: onNextTarget) {
                    Text(nextSetText)
                        .font(.footnote)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .accessibilityHint(Text("Choisis l'exercice et l'objectif de la série suivante"))
            } else if let name = status.plannedExerciseName, let planned = status.planned {
                Text("Ensuite : \(name) \(planned.number)/\(planned.ofSets)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// « Ensuite : série 4 · Squat · 10 × 40 kg ».
    private var nextSetText: String {
        let parts = [
            String(localized: "Série \(status.sets + 1)"),
            status.exerciseName,
            setText(reps: status.reps, loadKilograms: status.loadKilograms)
        ]
        return String(localized: "Ensuite : \(parts.compactMap(\.self).joined(separator: " · "))")
    }
}
