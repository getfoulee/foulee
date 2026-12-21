import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// What the watch counted beyond Santé (#881): a strength session's sets,
/// exercise by exercise, and an interval plan's steps.
///
/// Shown only when the watch sent them: a session from another app, or
/// recorded before #881, has nothing here.
struct WorkoutDetailSets: View {
    /// The details of the session's legs, from the iPhone's own store: the
    /// detail screen reads its figures from them too.
    @Binding var details: [SessionDetail]
    /// Whether the sport counts sets (#903): a strength session the watch
    /// sent none for says so rather than showing nothing.
    var expectsSets = false
    /// The detail whose sets are being corrected (#882).
    @State private var editing: SessionDetail?
    /// The exercise whose progress is open (#885).
    @State private var progress: ExerciseProgress?
    /// Corrections saved, each one felt (#1341).
    @State private var saves = 0

    var body: some View {
        content
            .sheet(item: $progress) { item in
                StrengthExerciseSheet(name: item.name, history: item.history) { progress = nil }
            }
            .sheet(item: $editing) { detail in
                StrengthSetsEditor(
                    detail: detail,
                    onSave: { save($0) },
                    onCancel: { editing = nil }
                )
            }
            .sensoryFeedback(FouleeHaptic.success, trigger: saves)
    }

    private func showProgress(of exercise: StrengthExerciseID?, in detail: SessionDetail) {
        guard let exercise else { return }
        let history = StrengthProgress.history(of: exercise, in: SessionDetailStore.all())
        progress = ExerciseProgress(id: exercise.rawValue, name: detail.exerciseName(exercise), history: history)
    }

    private func save(_ detail: SessionDetail) {
        SessionDetailStore.add(detail)
        if let index = details.firstIndex(where: { $0.leg == detail.leg }) {
            details[index] = detail
        }
        editing = nil
        saves += 1
    }

    @ViewBuilder
    private var content: some View {
        if expectsSets, !details.contains(where: { !($0.strength?.sets.isEmpty ?? true) }) {
            section("Séries") {
                Text("Aucune série notée sur ta montre pour cette séance.")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        ForEach(Array(details.enumerated()), id: \.offset) { _, detail in
            if let strength = detail.strength, !strength.sets.isEmpty {
                section("Séries", edit: { editing = detail }, rows: {
                    headline(SessionFigures.strength(strength.sets))
                    ForEach(StrengthProgress.records(in: detail, among: SessionDetailStore.all()), id: \.exercise) { record in
                        Label(
                            "Nouveau record : \(detail.exerciseName(record.exercise)) \(loadText(kilograms: record.loadKilograms))",
                            systemImage: FouleeIcon.record
                        )
                        .font(FouleeFont.footnote.weight(.semibold))
                        .foregroundStyle(ReadablePalette.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(Array(strength.blocks.enumerated()), id: \.offset) { _, block in
                        Button { showProgress(of: block.exercise, in: detail) } label: {
                        row(
                            title: block.exercise.map(detail.exerciseName) ?? String(localized: "Exercice libre"),
                            value: block.text(),
                            spoken: block.spokenText(),
                            caption: String(localized: "\(block.sets.count) séries")
                        )
                        }
                        .buttonStyle(.plain)
                        .disabled(block.exercise == nil)
                    }
                })
            }
            if let steps = detail.intervals, !steps.isEmpty {
                section("Intervalles") {
                    headline(SessionFigures.intervals(steps))
                    ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                        row(
                            title: [step.kind.label, step.repetition.map(String.init)].compactMap(\.self).joined(separator: " "),
                            value: shortDurationText(seconds: step.duration),
                            spoken: spokenDurationText(seconds: step.duration),
                            caption: step.distanceMeters.map { IntervalPlan.Goal.distance(meters: $0).label() }
                        )
                    }
                }
            }
        }
    }

    /// « 18 séries · 5 exercices · 4 200 kg », « 10 × 400 m · 15 min
    /// d'effort · meilleure en 1 min 31 »: what the session was, above its
    /// rows (#903).
    private func headline(_ figures: [SessionFigure]) -> some View {
        Text(figures.map(\.text).joined(separator: " · "))
            .font(FouleeFont.headline)
            .monospacedDigit()
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(Text(figures.map { "\($0.spokenTitle) : \($0.spokenValue)" }.joined(separator: ", ")))
    }

    private func section(
        _ title: LocalizedStringKey,
        edit: (() -> Void)? = nil,
        @ViewBuilder rows: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .textCase(.uppercase)
                    .font(FouleeFont.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .tracking(1)
                Spacer()
                if let edit {
                    Button("Modifier", action: edit)
                        .font(FouleeFont.footnote.weight(.semibold))
                        .foregroundStyle(ReadablePalette.purpleText)
                }
            }
            VStack(spacing: 10) {
                rows()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .fouleeGlass(cornerRadius: 22)
    }

    private func row(title: String, value: String, spoken: String, caption: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(FouleeFont.body.weight(.semibold))
                if let caption {
                    Text(caption)
                        .font(FouleeFont.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(value)
                .font(FouleeFont.body)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text([title, caption].compactMap(\.self).joined(separator: ", ")))
        .accessibilityValue(Text(spoken))
    }
}

/// An exercise's progress, as the sheet shows it (#885).
private struct ExerciseProgress: Identifiable {
    let id: String
    let name: String
    let history: [ExerciseSession]
}
