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

    @State private var rows: [Row]

    /// One set under an identity of its own, which a set does not have: a
    /// section is told from the others by it, never by its place in the list.
    private struct Row: Identifiable {
        let id = UUID()
        var set: StrengthSet
    }

    init(detail: SessionDetail, onSave: @escaping (SessionDetail) -> Void, onCancel: @escaping () -> Void) {
        self.detail = detail
        self.onSave = onSave
        self.onCancel = onCancel
        _rows = State(initialValue: (detail.strength?.sets ?? []).map { Row(set: $0) })
    }

    var body: some View {
        NavigationStack {
            Form {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    Section("Série \(index + 1)") {
                        StrengthSetFields(entry: binding(to: row), detail: detail)
                        // A button: a section has no swipe to delete.
                        Button("Supprimer la série", systemImage: FouleeIcon.delete, role: .destructive) {
                            rows.remove(id: row.id)
                        }
                    }
                }
                Section {
                    Button("Ajouter une série", systemImage: FouleeIcon.add) {
                        rows.append(Row(set: .added(after: sets, sessionStart: detail.start)))
                    }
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
        // A swipe down would drop the corrections without a word: with any
        // unsaved, the sheet closes by « Annuler » or « Enregistrer » only.
        .interactiveDismissDisabled(sets != (detail.strength?.sets ?? []))
    }

    private var sets: [StrengthSet] { rows.map(\.set) }

    private var edited: SessionDetail {
        var edited = detail
        edited.strength = StrengthSession(sets: sets)
        return edited
    }

    /// Writes to the set by its identity: a write that arrives after the set
    /// was deleted changes nothing.
    private func binding(to row: Row) -> Binding<StrengthSet> {
        Binding { row.set } set: { set in
            var edited = row
            edited.set = set
            rows.update(edited)
        }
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
            Stepper(value: loadBinding, in: loads.range, step: step) {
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

    private var loads: LoadScale { LoadScale() }

    private var step: Double {
        loads.step(for: entry.exercise.flatMap(StrengthCatalog.exercise)?.equipment, else: 0.5)
    }

    private var repsBinding: Binding<Int> {
        Binding { entry.reps ?? StrengthEntry.defaultReps } set: { entry.reps = $0 }
    }

    /// The load as it is entered, kilograms or pounds; stored in kilograms.
    private var loadBinding: Binding<Double> {
        Binding { loads.entered(kilograms: entry.loadKilograms ?? 0) } set: {
            entry.loadKilograms = loads.kilograms(stepped: $0, by: step)
        }
    }

    private var bodyWeightBinding: Binding<Bool> {
        Binding { entry.loadKilograms == nil } set: { atBodyWeight in
            let equipment = entry.exercise.flatMap(StrengthCatalog.exercise)?.equipment
            entry.loadKilograms = atBodyWeight ? nil : (equipment.flatMap(loads.defaultLoad) ?? loads.fallbackLoad)
        }
    }
}
