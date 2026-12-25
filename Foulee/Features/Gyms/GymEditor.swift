import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// One gym (#983): its name, then the empty weight of each bar or machine —
/// the leg press sled, the Smith bar, the deadlift bar. Pushed, with
/// « Annuler » where the back button was, like the routine editor, and
/// confirmed the same way once something was changed.
struct GymEditor: View {
    var onSave: (Gym) -> Void
    var onCancel: () -> Void

    @State private var name: String
    @State private var weights: [EmptyWeight]
    private let opened: Gym

    /// One row: an exercise and what its bar or machine weighs empty.
    private struct EmptyWeight: Identifiable {
        let id = UUID()
        var exercise: StrengthExerciseID
        var kilograms: Double
    }

    /// What a new row offers first: the machines whose empty weight changes
    /// most from one gym to the next.
    private static let suggested = ["leg-press", "smith-machine-squat", "hack-squat", "squat", "deadlift", "bench-press"]
        .map(StrengthExerciseID.init(rawValue:))

    init(gym: Gym, onSave: @escaping (Gym) -> Void, onCancel: @escaping () -> Void) {
        self.onSave = onSave
        self.onCancel = onCancel
        opened = gym
        _name = State(initialValue: gym.name)
        _weights = State(initialValue: gym.exercisesWithEmptyWeight.map {
            EmptyWeight(exercise: $0, kilograms: gym.emptyWeight(of: $0) ?? 0)
        })
    }

    var body: some View {
        Form {
            Section("Nom") {
                TextField("Nom", text: $name)
                    .onChange(of: name) { _, name in
                        if name.count > Routine.nameLimit { self.name = String(name.prefix(Routine.nameLimit)) }
                    }
            }
            Section {
                ForEach($weights) { $row in
                    StrengthExercisePicker(selection: $row.exercise)
                    // In kilograms by 0.5 or in pounds by 1, stored in kilograms.
                    Stepper(
                        value: Binding(
                            get: { loads.entered(kilograms: row.kilograms) },
                            set: { row.kilograms = loads.kilograms(stepped: $0, by: loads.emptyWeightStep) }
                        ),
                        in: loads.emptyWeightStep...loads.range.upperBound,
                        step: loads.emptyWeightStep
                    ) {
                        LabeledContent("À vide", value: loadText(kilograms: row.kilograms))
                    }
                    .accessibilityLabel(Text("Poids à vide"))
                    .accessibilityValue(Text(spokenLoadText(kilograms: row.kilograms)))
                }
                .onDelete { weights.remove(atOffsets: $0) }
                Button("Ajouter une machine", systemImage: FouleeIcon.add, action: add)
            } header: {
                Text("Poids à vide")
            } footer: {
                Text("Le poids de la barre ou du plateau sans disque. Sur ta montre, tu n'entres que les disques ajoutés.")
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .navigationBarBackButtonHidden()
        .editorCancel(hasUnsavedChanges: gym.hasUnsavedChanges(since: opened), action: onCancel)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") { onSave(gym) }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private var loads: LoadScale { LoadScale() }

    /// The first suggested machine not listed yet, at its usual weight.
    private func add() {
        let listed = Set(weights.map(\.exercise))
        let exercise = Self.suggested.first { !listed.contains($0) } ?? Self.suggested[0]
        let equipment = StrengthCatalog.exercise(exercise)?.equipment
        weights.append(EmptyWeight(exercise: exercise, kilograms: equipment.flatMap(loads.defaultLoad) ?? loads.fallbackLoad))
    }

    /// The gym as edited; a machine listed twice keeps its last row.
    private var gym: Gym {
        var gym = Gym(id: opened.id, name: name.trimmingCharacters(in: .whitespaces))
        for row in weights { gym.setEmptyWeight(row.kilograms, for: row.exercise) }
        return gym
    }
}
