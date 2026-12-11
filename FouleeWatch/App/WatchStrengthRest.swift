import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import WatchKit

/// Between two sets (#876): once a set of a free session is done, « Repos »
/// or « Autre exercice » (#981); the rest counted down, large, then the time
/// since it ended, the set to come, and « Commencer la série » — the next
/// set never starts on its own, the person may still be on the way to the
/// machine.
///
/// Buzzes ten seconds before the end of the rest and at the end, when it
/// hands back to the store so the screen shows the wait even between two
/// batches from HealthKit.
struct WatchStrengthRest: View {
    let status: StrengthStatus
    var isPaused = false
    var onStart: () -> Void
    var onEnd: () -> Void
    /// « Exercice »: names the set just done (#878).
    var onPickExercise: () -> Void = {}
    /// « 10 × 40 kg »: its reps and load (#877).
    var onEnterSet: () -> Void = {}
    /// « Repos » and « Autre exercice », once a set of a free session is
    /// done (#981).
    var onRest: () -> Void = {}
    var onOtherExercise: () -> Void = {}

    var body: some View {
        VStack(spacing: 6) {
            timer
            if !status.awaitsChoice {
                Text(nextText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button(action: onPickExercise) {
                Text(status.exerciseName ?? String(localized: "Choisir l'exercice"))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
            .accessibilityHint(Text("Nomme la série que tu viens de faire"))
            Button(action: onEnterSet) {
                Text(setText(reps: status.reps, loadKilograms: status.loadKilograms) ?? String(localized: "Répétitions et charge"))
                    .monospacedDigit()
            }
            .accessibilityHint(Text("Règle les répétitions et la charge à la couronne"))
            if status.awaitsChoice {
                Button(action: onRest) {
                    Label(String(localized: "Repos \(status.rest.label())"), systemImage: "timer")
                }
                .tint(SessionActivity.strength.tint)
                .accessibilityHint(Text("Lance le repos avant la série suivante"))
                Button("Autre exercice", systemImage: "arrow.left.arrow.right", action: onOtherExercise)
                    .accessibilityHint(Text("Passe à un autre exercice sans repos"))
            } else {
                Button("Commencer la série", systemImage: "play.fill", action: onStart)
                    .tint(SessionActivity.strength.tint)
                    .disabled(isPaused)
                    .accessibilityHint(Text("Lance la série suivante"))
            }
        }
        .task(id: status.restUntil) {
            guard let restUntil = status.restUntil else { return }
            await countDown(to: restUntil)
        }
    }

    /// The set just done, the rest left, or once it is over, the time since
    /// it ended.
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
        } else if let readySince = status.readySince {
            Text("Repos terminé")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(timerInterval: readySince...Date.distantFuture, countsDown: false)
                .scaledNumericFont(size: 34, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel(Text("Depuis la fin du repos"))
                .accessibilityValue(spokenDurationText(seconds: Date.now.timeIntervalSince(readySince)))
        }
    }

    /// « Série 3 ensuite », or under a routine « Ensuite : Squat 1/4 ».
    private var nextText: String {
        guard let planned = status.planned, let name = status.plannedExerciseName else {
            return String(localized: "Série \(status.sets + 1) ensuite")
        }
        return String(localized: "Ensuite : \(name) \(planned.number)/\(planned.ofSets)")
    }

    private func countDown(to restUntil: Date) async {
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

/// Under the figures (#876): the set to come or under way, and the one
/// action of the page — « Commencer la série » before the first set,
/// « Série terminée » during one.
struct WatchStrengthSetButton: View {
    let status: StrengthStatus
    var onStartSet: () -> Void
    var onFinishSet: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            heading
            if status.readySince != nil {
                Button("Commencer la série", systemImage: "play.fill", action: onStartSet)
                    .tint(SessionActivity.strength.tint)
                    .accessibilityHint(Text("Lance la série quand tu es en place"))
            } else {
                Button("Série terminée", systemImage: "checkmark", action: onFinishSet)
                    .tint(SessionActivity.strength.tint)
            }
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
