import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Routines » (#883): the gym sessions and interval plans prepared on the
/// iPhone, which the watch offers when a session starts (#884). Created,
/// renamed, reordered and deleted here.
struct RoutinesScreen: View {
    @State private var store = RoutineStore()
    @State private var editing: Routine?

    var body: some View {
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
            }
            Section {
                Button("Nouvelle routine de renfo", systemImage: "plus") {
                    editing = Routine(name: String(localized: "Ma routine"), content: .strength([]))
                }
                Button("Nouvelles intervalles", systemImage: "plus") {
                    editing = Routine(name: String(localized: "Mes intervalles"), content: .intervals(sport: .running, plan: .standard))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .navigationTitle("Routines")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar { EditButton() }
        .sheet(item: $editing) { routine in
            RoutineEditor(routine: routine) { saved in
                store.save(saved)
                editing = nil
            } onCancel: {
                editing = nil
            }
        }
    }
}

/// One routine in the list: its name, its sport, what it holds.
private struct RoutineRow: View {
    let routine: Routine

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: routine.activity.icon)
                .scaledSystemFont(size: 16, weight: .semibold)
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(routine.activity.tint.gradient, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(routine.name)
                    .font(FouleeFont.headline)
                Text("\(routine.activity.label) · \(routine.summary())")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
