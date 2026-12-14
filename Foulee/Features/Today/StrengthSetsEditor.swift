import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Corrects the sets of a strength session after the fact (#882): the
/// exercise, the reps and the load of each, a set added or removed.
///
/// Only Foulée's own detail changes: the workout in Santé is never rewritten.
struct StrengthSetsEditor: View {
    let detail: SessionDetail
    var onSave: (SessionDetail) -> Void
    var onCancel: () -> Void

    @State private var sets: [StrengthSet]

    init(detail: SessionDetail, onSave: @escaping (SessionDetail) -> Void, onCancel: @escaping () -> Void) {
        self.detail = detail
        self.onSave = onSave
        self.onCancel = onCancel
        _sets = State(initialValue: detail.strength?.sets ?? [])
    }

    var body: some View {
        NavigationStack {
            Form {
                ForEach(sets.indices, id: \.self) { index in
                    Section("Série \(index + 1)") {
                        StrengthSetFields(entry: $sets[index], detail: detail)
                    }
                }
                .onDelete { sets.remove(atOffsets: $0) }
                Section {
                    Button("Ajouter une série", systemImage: FouleeIcon.add) { addSet() }
                }
            }
            .navigationTitle("Séries")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler", role: .cancel, action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { onSave(edited) }
                }
            }
        }
    }

    private var edited: SessionDetail {
        var edited = detail
        edited.strength = StrengthSession(sets: sets)
        return edited
    }

    /// A set like the last one, added at its end: its real time is unknown.
    private func addSet() {
        guard let last = sets.last else {
            sets.append(StrengthSet(start: detail.start, end: detail.start))
            return
        }
        var next = last
        next.start = last.end
        sets.append(next)
    }
}

/// One set's exercise, reps and load (#882).
private struct StrengthSetFields: View {
    @Binding var entry: StrengthSet
    let detail: SessionDetail

    var body: some View {
        Picker("Exercice", selection: $entry.exercise) {
            Text("Exercice libre").tag(StrengthExerciseID?.none)
            ForEach(choices, id: \.id) { exercise in
                Text(exercise.name).tag(Optional(exercise.id))
            }
        }
        .pickerStyle(.navigationLink)
        Stepper(value: repsBinding, in: StrengthEntry.repsRange) {
            LabeledContent("Répétitions", value: entry.reps.map(String.init) ?? "—")
        }
        Toggle("Poids du corps", isOn: bodyWeightBinding)
        if let load = entry.loadKilograms {
            Stepper(value: loadBinding, in: StrengthEntry.loadRange, step: step) {
                LabeledContent("Charge", value: loadText(kilograms: load))
            }
            .accessibilityValue(Text(spokenLoadText(kilograms: load)))
        }
    }

    /// The catalogue, with the watch's own exercises this session used.
    private var choices: [(id: StrengthExerciseID, name: String)] {
        let custom = detail.exerciseNames.map { (id: $0.key, name: $0.value) }
        let catalogue = StrengthCatalog.all.map { (id: $0.id, name: $0.name) }
        return (custom + catalogue).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var step: Double {
        entry.exercise.flatMap(StrengthCatalog.exercise)?.equipment.loadStep ?? 0.5
    }

    private var repsBinding: Binding<Int> {
        Binding { entry.reps ?? StrengthEntry.defaultReps } set: { entry.reps = $0 }
    }

    private var loadBinding: Binding<Double> {
        Binding { entry.loadKilograms ?? 0 } set: { entry.loadKilograms = $0 }
    }

    private var bodyWeightBinding: Binding<Bool> {
        Binding { entry.loadKilograms == nil } set: { atBodyWeight in
            entry.loadKilograms = atBodyWeight ? nil : (entry.exercise.flatMap(StrengthCatalog.exercise)?.equipment.defaultLoad ?? 20)
        }
    }
}
