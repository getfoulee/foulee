import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Before a free strength session (#949, #997): the first exercise, at once.
///
/// The gym first when there are some (#984), then the recent exercises, the
/// catalogue by muscle and a new one. An exercise opens « Objectif »: the
/// reps and load aimed at, filled in with the last time's. « Prêt » opens the
/// session, which then waits for « Commencer la série » (#977).
/// « Sans exercice » opens it with nothing named.
///
/// A routine, the iPhone and Siri skip this screen.
struct WatchStrengthStartView: View {
    let activity: SessionActivity
    let library: StrengthExerciseLibrary
    let lastSets: StrengthLastSets
    /// The gyms prepared on the iPhone, and the one chosen last (#984).
    let gyms: [Gym]
    @State var gym: Gym?
    var onChooseGym: (UUID?) -> Void = { _ in }
    /// Keeps a new exercise and gives its identifier; `nil` for a blank name.
    var onCreate: (String) -> StrengthExerciseID?
    /// Opens the session; `nil` for one with no exercise named.
    var onStart: (StrengthSetDetails?) -> Void
    var onCancel: () -> Void

    /// The exercise chosen, waiting for its objective.
    @State private var chosen: StrengthExerciseID?

    var body: some View {
        NavigationStack {
            WatchExercisePicker(
                library: library,
                noExercise: "Sans exercice",
                title: "Premier exercice",
                onChoose: { id in
                    guard let id else { return onStart(nil) }
                    chosen = id
                },
                onCreate: { name in
                    guard let id = onCreate(name) else { return }
                    chosen = id
                },
                header: { gymPicker }
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    WatchActivityCancelButton(cancel: onCancel)
                }
            }
        }
        .sheet(isPresented: Binding(get: { chosen != nil }, set: { if !$0 { chosen = nil } })) {
            if let id = chosen {
                let last = lastSets.firstSet(of: id)
                NavigationStack {
                    WatchSetEntry(
                        reps: last.reps,
                        loadKilograms: last.loadKilograms,
                        equipment: library.exercise(id)?.equipment,
                        emptyWeight: gym?.emptyWeight(of: id),
                        title: "Objectif",
                        lastTime: lastSets.lastTimeText(of: id),
                        confirmTitle: "Prêt",
                        confirmIcon: "checkmark"
                    ) { reps, load in
                        onStart(StrengthSetDetails(exercise: id, reps: reps, loadKilograms: load))
                    }
                }
            }
        }
    }

    @ViewBuilder private var gymPicker: some View {
        if !gyms.isEmpty {
            Picker("Salle", selection: Binding(
                get: { gym?.id },
                set: { id in
                    gym = gyms.first { $0.id == id }
                    onChooseGym(id)
                }
            )) {
                Text("Aucune").tag(UUID?.none)
                ForEach(gyms) { Text($0.name).tag(UUID?.some($0.id)) }
            }
            .accessibilityHint(Text("Les poids à vide de ses machines s'ajoutent aux disques"))
        }
    }
}
