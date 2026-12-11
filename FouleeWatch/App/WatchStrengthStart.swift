import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Before a free strength session (#949), two starts:
///
/// - « Planifier »: the exercise, by muscle, then its reps and load, filled
///   in with its last set; the session starts on that set.
/// - « Exercice libre »: at once, named by a few dictated words or not.
///
/// Nothing changes once it runs: the rest still names the set and corrects
/// its reps and load. A routine, the iPhone and Siri skip this screen.
///
/// With gyms prepared on the iPhone (#984), « Salle » comes first: the one
/// chosen last, kept for the next sessions, routines included.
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
    /// Starts the session; `nil` for a free set with no name.
    var onStart: (StrengthSetDetails?) -> Void
    var onCancel: () -> Void

    @State private var name = ""
    /// The exercise chosen under « Planifier », waiting for its reps and load.
    @State private var planned: StrengthSetDetails?

    var body: some View {
        NavigationStack {
            List {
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
                NavigationLink {
                    WatchExercisePicker(
                        library: library,
                        onChoose: { id in
                            guard let id else { return onStart(nil) }
                            planned = lastSets.firstSet(of: id)
                        },
                        onCreate: { newName in
                            guard let id = onCreate(newName) else { return }
                            planned = lastSets.firstSet(of: id)
                        }
                    )
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("Planifier", systemImage: "list.bullet.clipboard")
                            .font(.headline)
                        Text("Exercice, répétitions et charge")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityHint(Text("Choisis l'exercice, puis les répétitions et la charge"))
                Section {
                    TextField("Ce que tu fais (facultatif)", text: $name)
                        .accessibilityHint(Text("Dicte le nom de l'exercice, ou laisse vide"))
                    Button("Exercice libre", systemImage: "play.fill", action: startFree)
                        .tint(activity.tint)
                        .accessibilityHint(Text("Démarre la séance tout de suite"))
                }
            }
            .navigationTitle(Text(activity.label))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    WatchActivityCancelButton(cancel: onCancel)
                }
            }
        }
        .sheet(isPresented: Binding(get: { planned != nil }, set: { if !$0 { planned = nil } })) {
            if let planned, let id = planned.exercise {
                NavigationStack {
                    WatchSetEntry(
                        reps: planned.reps,
                        loadKilograms: planned.loadKilograms,
                        equipment: library.exercise(id)?.equipment,
                        emptyWeight: gym?.emptyWeight(of: id),
                        confirmTitle: "Démarrer",
                        confirmIcon: "play.fill"
                    ) { reps, load in
                        onStart(StrengthSetDetails(exercise: id, reps: reps, loadKilograms: load))
                    }
                }
            }
        }
    }

    /// « Exercice libre »: the name typed or dictated becomes an exercise of
    /// the person's, kept like one created at the rest.
    private func startFree() {
        onStart(onCreate(name).map { StrengthSetDetails(exercise: $0) })
    }
}
