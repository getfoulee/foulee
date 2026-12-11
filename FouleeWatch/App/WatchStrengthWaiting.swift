import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The wait for a set (#994): nothing runs, so nothing on screen moves. The
/// exercise, the set and its target, large, then « Commencer la série » — a
/// set never starts on its own (#977).
struct WatchStrengthWaiting: View {
    let status: StrengthStatus
    var isPaused = false
    var onStart: () -> Void
    /// « Changer d'exercice »: the set to come, done on another (#994).
    var onChangeExercise: () -> Void
    /// The objective, tapped to change it (#997).
    var onSetTarget: () -> Void = {}

    var body: some View {
        VStack(spacing: 6) {
            Button(action: onSetTarget) {
                VStack(spacing: 2) {
                    Text(title)
                        .font(.title3.weight(.semibold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .multilineTextAlignment(.center)
                    Text(subtitle)
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(SessionActivity.strength.tint)
                        .multilineTextAlignment(.center)
                }
            }
            .buttonStyle(.plain)
            .disabled(status.planned != nil)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("Règle l'objectif de la série"))
            Button("Commencer la série", systemImage: "play.fill", action: onStart)
                .tint(SessionActivity.strength.tint)
                .disabled(isPaused)
                .accessibilityHint(Text("Lance la série quand tu es en place"))
            if status.planned == nil {
                Button("Changer d'exercice", systemImage: "arrow.left.arrow.right", action: onChangeExercise)
                    .accessibilityHint(Text("Choisis l'exercice de la série à venir"))
            }
        }
    }

    /// The exercise, or « Série 3 » when none is named.
    private var title: String {
        if let name = status.plannedExerciseName { return name }
        return status.exerciseName ?? String(localized: "Série \(status.sets + 1)")
    }

    /// « Série 3 · 10 × 90 kg », or under a routine « 2/4 · 10 × 40 kg ».
    private var subtitle: String {
        if let planned = status.planned {
            return "\(planned.number)/\(planned.ofSets) · \(planned.targetText())"
        }
        let set = status.exerciseName == nil ? nil : String(localized: "Série \(status.sets + 1)")
        return [set, setText(reps: status.reps, loadKilograms: status.loadKilograms)]
            .compactMap(\.self)
            .joined(separator: " · ")
    }
}

/// The set under way (#994): its own time, large, from 0:00 at « Commencer
/// la série ».
struct WatchStrengthSetClock: View {
    let since: Date

    var body: some View {
        Text(timerInterval: since...since.addingTimeInterval(WatchWorkoutMetrics.clockSpan), countsDown: false)
            .scaledNumericFont(size: 34, weight: .semibold)
            .foregroundStyle(SessionActivity.strength.tint)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .accessibilityLabel(Text("Durée de la série"))
            .accessibilityValue(spokenDurationText(seconds: Date.now.timeIntervalSince(since)))
    }
}

/// A strength session's own time, small and grey above its page (#994): the
/// large figure is the set's or the rest's.
struct WatchStrengthSessionClock: View {
    let metrics: WatchWorkoutMetrics

    var body: some View {
        HStack(spacing: 4) {
            Text("Séance")
                .font(.footnote)
            WatchSessionClock(metrics: metrics, size: 15)
        }
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}
