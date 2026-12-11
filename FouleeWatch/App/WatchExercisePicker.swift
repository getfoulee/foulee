import FouleeDomain
import SwiftUI

/// Names the set just done (#878): the recent exercises first, then the
/// catalogue by muscle group, a new exercise, or none.
///
/// A choice closes the sheet; the system's close button keeps the exercise in
/// place (ADR 0008). Inside a `NavigationStack` the caller owns: the sheet of
/// the rest, or the start of a free session (#949).
struct WatchExercisePicker<Header: View>: View {
    let library: StrengthExerciseLibrary
    /// The row that names no exercise: « Exercice libre », or at the start
    /// of a session « Sans exercice » (#997).
    var noExercise: LocalizedStringKey = "Exercice libre"
    var title: LocalizedStringKey = "Exercice"
    var onChoose: (StrengthExerciseID?) -> Void
    var onCreate: (String) -> Void
    /// Above the exercises: the gym, at the start of a session (#997).
    @ViewBuilder var header: () -> Header

    @State private var newName = ""

    var body: some View {
        List {
            header()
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
                Button(noExercise) { onChoose(nil) }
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
