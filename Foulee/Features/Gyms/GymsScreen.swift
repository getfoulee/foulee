import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Salles » (#983): each gym and what its bars and machines weigh empty,
/// so the watch adds the plates entered to it (#984).
struct GymsScreen: View {
    /// Réglages' own, like the routines' (#917).
    let store: GymStore
    @State private var editing: Gym?

    var body: some View {
        Group {
            if store.items.isEmpty {
                empty
            } else {
                list
            }
        }
        .navigationTitle("Salles")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar { if !store.items.isEmpty { EditButton() } }
        .sensoryFeedback(FouleeHaptic.success, trigger: store.items)
        // Pushed, not a sheet on the Réglages sheet (#917).
        .navigationDestination(isPresented: Binding(
            get: { editing != nil },
            set: { if !$0 { editing = nil } }
        )) {
            if let gym = editing {
                GymEditor(gym: gym) { saved in
                    store.save(saved)
                    editing = nil
                } onCancel: {
                    editing = nil
                }
            }
        }
    }

    private var list: some View {
        List {
            Section {
                ForEach(store.items) { gym in
                    Button { editing = gym } label: {
                        GymRow(gym: gym)
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { store.delete(at: $0) }
                .onMove { store.move(from: $0, to: $1) }
            } footer: {
                Text("Ta montre te demande ta salle au début d'une séance de renfo.")
                    .font(FouleeFont.footnote)
            }
            Section { newGymButton }
        }
        .scrollContentBackground(.hidden)
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("Aucune salle", systemImage: FouleeIcon.gym)
        } description: {
            Text("Note le poids à vide des barres et des machines de ta salle : ta montre ajoutera les disques.")
        } actions: {
            newGymButton
                .buttonStyle(.borderedProminent)
        }
    }

    private var newGymButton: some View {
        Button("Ajouter une salle", systemImage: FouleeIcon.add) {
            editing = Gym(name: String(localized: "Ma salle"))
        }
    }
}

/// One gym in the list: its name and how many machines it knows.
private struct GymRow: View {
    let gym: Gym

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: FouleeIcon.gym)
                .scaledSystemFont(size: 16, weight: .semibold)
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(ActivityPalette.training.gradient, in: RoundedRectangle(cornerRadius: FouleeRadius.icon, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(gym.name)
                    .font(FouleeFont.headline)
                Text("\(gym.exercisesWithEmptyWeight.count) poids à vide")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
