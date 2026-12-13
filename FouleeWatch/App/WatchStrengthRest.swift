import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import WatchKit

/// Between two sets (#876): once a set of a free session is done, « Repos »
/// or « Autre exercice » (#981); the rest counted down, large, and the set to
/// come. « Repos » and « Commencer la série » are pinned below (#1033).
///
/// The buzz at the end of the rest is the pager's, so it sounds whatever page
/// is up (#1009): see `restAlert(until:onEnd:)`.
struct WatchStrengthRest: View {
    let status: StrengthStatus
    /// « Exercice »: names the set just done (#878).
    var onPickExercise: () -> Void = {}
    /// « Fait : 10 × 40 kg »: its reps and load (#877).
    var onEnterSet: () -> Void = {}
    /// « Ensuite : série 2 · 10 × 40 kg »: the next set's objective (#997).
    var onSetTarget: () -> Void = {}
    /// « Autre exercice », once a set of a free session is done (#981).
    var onOtherExercise: () -> Void = {}

    var body: some View {
        VStack(spacing: 6) {
            timer
            if status.exerciseName == nil, status.planned == nil {
                Button("Choisir l'exercice", action: onPickExercise)
                    .accessibilityHint(Text("Nomme la série que tu viens de faire"))
            }
            setRow(
                caption: String(localized: "Série \(status.sets) faite"),
                value: setText(reps: status.doneReps, loadKilograms: status.doneLoadKilograms)
                    ?? String(localized: "Répétitions et charge"),
                action: onEnterSet
            )
            .accessibilityHint(Text("Corrige les répétitions et la charge de la série faite"))
            if !status.awaitsChoice {
                if status.planned == nil {
                    setRow(
                        caption: [String(localized: "Série \(status.sets + 1)"), status.exerciseName]
                            .compactMap(\.self)
                            .joined(separator: " · "),
                        value: setText(reps: status.reps, loadKilograms: status.loadKilograms)
                            ?? String(localized: "Répétitions et charge"),
                        tint: SessionActivity.strength.tint,
                        action: onSetTarget
                    )
                    .accessibilityHint(Text("Choisis l'exercice et l'objectif de la série suivante"))
                } else {
                    Text(nextText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            // « Repos » or « Commencer la série » is pinned below (#1033).
            if status.awaitsChoice {
                Button("Autre exercice", systemImage: "arrow.left.arrow.right", action: onOtherExercise)
                    .accessibilityHint(Text("Passe à un autre exercice sans repos"))
            }
        }
    }

    /// The set just done, or the rest left.
    @ViewBuilder private var timer: some View {
        if status.awaitsChoice {
            Label("Série \(status.sets) terminée", systemImage: "checkmark")
                .font(.headline)
                .foregroundStyle(SessionActivity.strength.tint)
        } else if let restUntil = status.restUntil {
            Text("Repos")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(timerInterval: Date.now...max(Date.now, restUntil), countsDown: true)
                .scaledNumericFont(size: 34, weight: .semibold)
                .foregroundStyle(MetricPalette.heartRate)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel(Text("Repos restant"))
                .accessibilityValue(spokenDurationText(seconds: restUntil.timeIntervalSinceNow))
        }
    }

    /// Under a routine, « Ensuite : Squat 1/4 ».
    private var nextText: String {
        guard let planned = status.planned, let name = status.plannedExerciseName else { return "" }
        return String(localized: "Ensuite : \(name) \(planned.number)/\(planned.ofSets)")
    }

    /// A set to touch to change it (#997): « Série 1 faite » over
    /// « 15 × 5 kg », with a pencil saying it can be changed.
    private func setRow(caption: String, value: String, tint: Color = .primary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text(caption)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(value)
                        .font(.body.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 4)
                Image(systemName: "pencil")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }

}

extension View {
    /// Buzzes ten seconds before the end of the rest and at the end, when it
    /// hands back to the store, which then waits for the next set (#994) even
    /// between two batches from HealthKit.
    ///
    /// On the pager, not on « Séance » (#1009): a page's task is cancelled
    /// when the person swipes to « Musique » or the `TabView` lets the page go,
    /// and the rest then ended in silence, against ADR 0028 D1.
    func restAlert(until restUntil: Date?, onEnd: @escaping () -> Void) -> some View {
        task(id: restUntil) {
            guard let restUntil else { return }
            let warning = restUntil.addingTimeInterval(-10).timeIntervalSinceNow
            if warning > 0 {
                guard (try? await Task.sleep(for: .seconds(warning))) != nil else { return }
                WKInterfaceDevice.current().play(.directionUp)
            }
            let end = restUntil.timeIntervalSinceNow
            if end > 0 {
                guard (try? await Task.sleep(for: .seconds(end))) != nil else { return }
            }
            WKInterfaceDevice.current().play(.notification)
            onEnd()
        }
    }
}

/// Under the figures of a set under way (#876): what it is. Its action,
/// « Série terminée », is pinned below (#1033).
struct WatchStrengthSetHeading: View {
    let status: StrengthStatus

    var body: some View {
        VStack(spacing: 4) {
            heading
        }
    }

    @ViewBuilder private var heading: some View {
        if let planned = status.planned, let name = status.plannedExerciseName {
            // Under a routine (#884): the set to do and its target.
            Text("\(name) · \(planned.number)/\(planned.ofSets)")
                .font(.footnote.weight(.semibold))
                .lineLimit(2)
                .multilineTextAlignment(.center)
            Text(planned.targetText())
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(SessionActivity.strength.tint)
        } else {
            Text([status.exerciseName, String(localized: "Série \(status.sets + 1)")].compactMap(\.self).joined(separator: " · "))
                .font(.footnote.weight(.semibold))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text("\(status.sets) séries terminées"))
            if let target = setText(reps: status.reps, loadKilograms: status.loadKilograms) {
                // The objective set before the set (#997).
                Text("Objectif \(target)")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(SessionActivity.strength.tint)
            }
        }
    }
}

/// What the session's pages do with a strength session's sets (#876), handed
/// down from the store as one value.
struct WatchStrengthActions {
    var startSet: () -> Void = {}
    var finishSet: () -> Void = {}
    var takeRest: () -> Void = {}
    var switchExercise: (StrengthExerciseID?) -> Void = { _ in }
    var switchToNewExercise: (String) -> Void = { _ in }
    var endRest: () -> Void = {}
    var chooseRest: (RestDuration) -> Void = { _ in }
    var library: () -> StrengthExerciseLibrary = { StrengthExerciseLibrary() }
    var chooseExercise: (StrengthExerciseID?) -> Void = { _ in }
    var createExercise: (String) -> Void = { _ in }
    var enterSet: (_ reps: Int, _ loadKilograms: Double?) -> Void = { _, _ in }
    var skipExercise: () -> Void = {}
    var addSet: () -> Void = {}
    var setTarget: (_ reps: Int, _ loadKilograms: Double?) -> Void = { _, _ in }
}

/// The rests on offer (#876): one tap chooses, the system's close button
/// keeps the one in place (ADR 0008).
struct WatchRestPicker: View {
    let current: RestDuration
    var onChoose: (RestDuration) -> Void

    var body: some View {
        List(RestDuration.presets, id: \.seconds) { rest in
            Button {
                onChoose(rest)
            } label: {
                HStack {
                    Text(rest.label())
                    Spacer()
                    if rest == current {
                        Image(systemName: "checkmark")
                            .foregroundStyle(SessionActivity.strength.tint)
                    }
                }
            }
            .accessibilityAddTraits(rest == current ? .isSelected : [])
        }
        .navigationTitle("Repos")
    }
}

/// What the session's pages do with an interval plan (#880).
struct WatchIntervalActions {
    var next: () -> Void = {}
    var refresh: () -> Void = {}
}
