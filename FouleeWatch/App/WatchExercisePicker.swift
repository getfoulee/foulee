import FouleeDomain
import SwiftUI

/// Names the set just done (#878): the recent exercises first, then the
/// catalogue by muscle group, a new exercise, or none.
///
/// A choice closes the sheet; the system's close button keeps the exercise in
/// place (ADR 0008).
struct WatchExercisePicker: View {
    let library: StrengthExerciseLibrary
    var onChoose: (StrengthExerciseID?) -> Void
    var onCreate: (String) -> Void

    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                if !library.recent.isEmpty {
                    Section("Récents") {
                        ForEach(library.recent) { row($0) }
                    }
                }
                Section("Par muscle") {
                    ForEach(StrengthMuscleGroup.allCases, id: \.self) { group in
                        NavigationLink(group.label) {
                            List(library.exercises(working: group)) { row($0) }
                                .navigationTitle(group.label)
                        }
                    }
                }
                Section {
                    TextField("Nouvel exercice", text: $newName)
                        .onSubmit { onCreate(newName) }
                    Button("Exercice libre") { onChoose(nil) }
                }
            }
            .navigationTitle("Exercice")
        }
    }

    private func row(_ exercise: StrengthExercise) -> some View {
        Button(exercise.name) { onChoose(exercise.id) }
    }
}
