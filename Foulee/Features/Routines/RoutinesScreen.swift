import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Routines » (#883): the gym sessions and interval plans prepared on the
/// iPhone, which the watch offers when a session starts (#884). Created,
/// renamed, reordered and deleted here.
struct RoutinesScreen: View {
    /// Réglages' own (#917): read once when Réglages opens, not on each pass
    /// of its body, and the count on its row follows what is changed here.
    let store: RoutineStore
    @State private var editing: Routine?

    var body: some View {
        Group {
            if store.routines.isEmpty {
                empty
            } else {
                list
            }
        }
        .navigationTitle("Routines")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar { if !store.routines.isEmpty { EditButton() } }
        // Pushed, not a sheet on the Réglages sheet (#917).
        .routineEditor(editing: $editing, store: store)
    }

    private var list: some View {
        List {
            Section {
                ForEach(store.routines) { routine in
                    Button { editing = routine } label: {
                        RoutineRow(routine: routine)
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { store.delete(at: $0) }
                .onMove { store.move(from: $0, to: $1) }
            } footer: {
                Text("Tes routines apparaissent sur ta montre au démarrage d'une séance.")
                    .font(FouleeFont.footnote)
            }
            Section { NewRoutineButtons { editing = $0 } }
        }
        .scrollContentBackground(.hidden)
    }

    /// Every routine deleted (#917): what they are for, and the way to make one.
    private var empty: some View {
        ContentUnavailableView {
            Label("Aucune routine", systemImage: ActivityGlyph.strength)
        } description: {
            Text("Prépare une séance de renfo ou des intervalles : ta montre te guidera.")
        } actions: {
            NewRoutineButtons { editing = $0 }
                .buttonStyle(.borderedProminent)
        }
    }
}

/// « Créer une routine » of renfo or of intervals, as a new routine to edit.
struct NewRoutineButtons: View {
    var create: (Routine) -> Void

    var body: some View {
        Button("Créer une routine de renfo", systemImage: FouleeIcon.add) {
            create(Routine(name: String(localized: "Ma routine"), content: .strength([])))
        }
        Button("Créer des intervalles", systemImage: FouleeIcon.add) {
            create(Routine(name: String(localized: "Mes intervalles"), content: .intervals(sport: .running, plan: .standard)))
        }
    }
}

/// One routine in the list: its name, its sport, what it holds.
struct RoutineRow: View {
    let routine: Routine

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: routine.activity.icon)
                .scaledSystemFont(size: 16, weight: .semibold)
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(routine.activity.tint.gradient, in: RoundedRectangle(cornerRadius: FouleeRadius.icon, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(routine.name)
                    .font(FouleeFont.headline)
                Text("\(routine.activity.label) · \(routine.summary())")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// `editing`, pushed in the editor (#917); saved in `store`, or dropped
    /// with « Annuler ».
    func routineEditor(editing: Binding<Routine?>, store: RoutineStore) -> some View {
        // A routine saved, felt (#919).
        sensoryFeedback(FouleeHaptic.success, trigger: store.routines)
        .navigationDestination(isPresented: Binding(
            get: { editing.wrappedValue != nil },
            set: { if !$0 { editing.wrappedValue = nil } }
        )) {
            if let routine = editing.wrappedValue {
                RoutineEditor(routine: routine) { saved in
                    store.save(saved)
                    editing.wrappedValue = nil
                } onCancel: {
                    editing.wrappedValue = nil
                }
            }
        }
    }
}
