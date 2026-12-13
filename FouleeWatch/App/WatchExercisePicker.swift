import FouleeDomain
import SwiftUI

/// Names the set just done (#878): « Sans exercice » and the recent
/// exercises first, the quickest ways on (#1034), then the catalogue by
/// muscle group and a new exercise.
///
/// A choice closes the sheet; the system's close button keeps the exercise in
/// place (ADR 0008). Inside a `NavigationStack` the caller owns: the sheet of
/// the rest, or the start of a free session (#949).
struct WatchExercisePicker<Header: View>: View {
    let library: StrengthExerciseLibrary
    var title: LocalizedStringKey = "Exercice"
    var onChoose: (StrengthExerciseID?) -> Void
    var onCreate: (String) -> Void
    /// Above the exercises: the gym, at the start of a session (#997).
    @ViewBuilder var header: () -> Header

    @State private var newName = ""

    var body: some View {
        List {
            header()
            // One tap from the list (#1034), the same words wherever it is
            // offered; the set it leaves unnamed reads « Exercice libre ».
            Button("Sans exercice", systemImage: "figure.strengthtraining.traditional") { onChoose(nil) }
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
            }
        }
        .navigationTitle(title)
    }

    private func row(_ exercise: StrengthExercise) -> some View {
        Button(exercise.name) { onChoose(exercise.id) }
    }
}

extension WatchExercisePicker where Header == EmptyView {
    init(library: StrengthExerciseLibrary, onChoose: @escaping (StrengthExerciseID?) -> Void, onCreate: @escaping (String) -> Void) {
        self.init(library: library, onChoose: onChoose, onCreate: onCreate) { EmptyView() }
    }
}
