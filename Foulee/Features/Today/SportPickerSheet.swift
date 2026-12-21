import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Autre sport » (issue #743): the favourites first, then every other sport
/// Foulée records. Choosing one makes it the sport the home's buttons start
/// (#1120); the button at the end of its row starts it at once (#1307).
struct SportPickerSheet: View {
    var sections: SportChoice.Sections
    /// The sport « Démarrer » starts now, checked.
    var current: SessionActivity
    /// A paired watch with Foulée: a row's button starts there, as the home's
    /// main button does, and the routines it runs are listed (#1307).
    var canStartOnWatch: Bool
    var onChoose: (SessionActivity) -> Void
    var onStart: (SessionActivity) -> Void
    var onClose: () -> Void

    /// The routines, under the sports (#1307). Read when the sheet opens.
    @State private var routines = RoutineStore()
    @State private var editing: Routine?

    var body: some View {
        // A stack so a routine opens its editor by a push, not a sheet on the
        // sheet (#917); its bar only shows once something is pushed.
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SheetHeader(eyebrow: "Choisir", title: "Quel sport ?")
                    group("Favoris", sports: sections.favorites)
                    group("Autres sports", sports: sections.others)
                    if canStartOnWatch && !routines.routines.isEmpty {
                        routineGroup
                    }
                }
                .screenColumn()
                .padding(.top, 28)
                .padding(.bottom, 20)
            }
            .scrollBounceBehavior(.basedOnSize)
            .overlay(alignment: .topTrailing) { SheetCloseButton(action: onClose) }
            .toolbar(.hidden, for: .navigationBar)
            .routineEditor(editing: $editing, store: routines)
        }
        .presentationBackground { SheetBackground() }
        .presentationDetents([.medium, .large])
    }

    /// « Routines » (#917, #1307): only the watch runs them, so they come
    /// after the sports and only with a watch. Created in Réglages; a touch and
    /// hold edits one.
    private var routineGroup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Routines")
                .font(FouleeFont.headline)
                .accessibilityAddTraits(.isHeader)
            ForEach(routines.routines) { routine in
                RoutineRow(routine: routine)
                    .padding(12)
                    .fouleeGlass(cornerRadius: FouleeRadius.inner)
                    .contextMenu {
                        Button("Modifier", systemImage: FouleeIcon.edit) { editing = routine }
                    }
                    .accessibilityAction(named: Text("Modifier")) { editing = routine }
            }
            Text("Lance une routine depuis ta montre.")
                .font(FouleeFont.footnote)
                .foregroundStyle(FouleeColor.secondaryText)
        }
    }

    @ViewBuilder
    private func group(_ title: LocalizedStringResource, sports: [SessionActivity]) -> some View {
        if !sports.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(FouleeFont.headline)
                    .accessibilityAddTraits(.isHeader)
                ForEach(sports, id: \.self) { sport in
                    SportPickerRow(
                        sport: sport,
                        isCurrent: sport == current,
                        startsOnWatch: canStartOnWatch,
                        select: { onChoose(sport) },
                        start: { onStart(sport) }
                    )
                }
            }
        }
    }
}

/// One sport: the row chooses it, the round button beside it starts it.
struct SportPickerRow: View {
    var sport: SessionActivity
    var isCurrent: Bool
    var startsOnWatch: Bool
    var select: () -> Void
    var start: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ChoiceRow(
                title: Text(verbatim: sport.label),
                subtitle: nil,
                systemIcon: sport.icon,
                isSelected: isCurrent,
                select: select
            )
            .accessibilityHint(Text("Choisit ce sport pour ta prochaine séance"))
            Button(action: start) {
                Image(systemName: startsOnWatch ? FouleeIcon.watch : FouleeIcon.play)
                    .font(FouleeFont.headline)
                    .foregroundStyle(FouleeColor.onAction)
                    .frame(width: 50, height: 50)
                    .background(FouleeColor.buttonGradient, in: Circle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(
                startsOnWatch
                    ? Text("Démarrer sur ta montre : \(sport.label)")
                    : Text("Démarrer : \(sport.label)")
            )
        }
    }
}

#Preview {
    SportPickerSheet(
        sections: SportChoice.sections(favorites: [.running]),
        current: .running,
        canStartOnWatch: true,
        onChoose: { _ in },
        onStart: { _ in },
        onClose: {}
    )
}
