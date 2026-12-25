import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Quel sport ? » (#743, #1414): the favourites first, then every other
/// sport this iPhone records. The row chooses a sport, the sport the home's
/// buttons start next (#1120); the round button at its end starts it at once
/// (#1307), on the device its label names. The first touch wins: one launch,
/// one request.
struct SportPickerSheet: View {
    var sections: SportChoice.Sections
    /// The sport « Démarrer » starts now, checked.
    var current: SessionActivity
    /// A paired watch with Foulée: a row's button starts there, as the home's
    /// main button does, and the routines it runs are listed (#1307).
    var canStartOnWatch: Bool
    var onFinish: (SportPickerAction) -> Void

    /// The routines, under the sports (#1307). Read once, when the sheet
    /// opens, and only with a watch to run them: a default value here would
    /// be built and decoded again at each render of the home.
    @State private var routines: RoutineStore?
    @State private var editing: Routine?
    @State private var latch = SportPickerLatch()

    var body: some View {
        // A stack so a routine opens its editor by a push, not a sheet on the
        // sheet (#917); its bar only shows once something is pushed.
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    SheetHeader(title: "Quel sport ?")
                        // Clear of the « × » in the corner.
                        .padding(.trailing, 56)
                    group("Tes favoris", sports: sections.favorites)
                    group("Autres sports", sports: sections.others)
                    // What only the wrist records (#1685): started there, and
                    // never the sport the home's button starts on the iPhone.
                    if canStartOnWatch {
                        group("Sur ta montre", sports: SportChoice.watchOnly, startsOnly: true)
                    }
                    if let routines, !routines.routines.isEmpty {
                        routineGroup(routines)
                            .routineEditor(editing: $editing, store: routines)
                    }
                }
                .screenColumn()
                .padding(.top, 28)
                .padding(.bottom, 20)
            }
            .scrollBounceBehavior(.basedOnSize)
            .overlay(alignment: .topTrailing) { SheetCloseButton { finish(.close) } }
            .toolbar(.hidden, for: .navigationBar)
        }
        .task {
            if canStartOnWatch, routines == nil { routines = RoutineStore() }
        }
        .presentationBackground { Wallpaper() }
        .presentationDetents([.medium, .large])
    }

    private func finish(_ action: SportPickerAction) {
        guard latch.claim(action) else { return }
        onFinish(action)
    }

    /// « Routines » (#917, #1307): only the watch runs them, so they come
    /// after the sports and only with a watch. Created in Réglages; a touch and
    /// hold edits one.
    private func routineGroup(_ routines: RoutineStore) -> some View {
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
    private func group(_ title: LocalizedStringResource, sports: [SessionActivity], startsOnly: Bool = false) -> some View {
        if !sports.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .sectionEyebrow()
                ForEach(Array(sports.enumerated()), id: \.element) { index, sport in
                    if index > 0 {
                        Rectangle()
                            .fill(FouleeColor.hairline)
                            .frame(height: 1)
                            .accessibilityHidden(true)
                    }
                    SportPickerRow(
                        sport: sport,
                        isCurrent: sport == current,
                        startsOnWatch: canStartOnWatch,
                        select: { finish(startsOnly ? .start(sport, onWatch: true) : .choose(sport)) },
                        choosesSport: !startsOnly,
                        start: { finish(.start(sport, onWatch: canStartOnWatch)) }
                    )
                }
            }
        }
    }
}

/// One sport: the row chooses it, the round button at its end starts it.
/// The current sport carries a check and the only Piste button, so the one
/// « Démarrer » already starts stands out from the others.
struct SportPickerRow: View {
    var sport: SessionActivity
    var isCurrent: Bool
    var startsOnWatch: Bool
    var select: () -> Void
    /// `false` for a sport only the watch records: the row starts it there,
    /// as its round button does.
    var choosesSport = true
    var start: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: select) {
                HStack(spacing: 16) {
                    tile
                    Text(verbatim: sport.label)
                        .font(FouleeFont.title3)
                        .foregroundStyle(FouleeColor.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if sport.sport.isBeta { BetaBadge() }
                    if isCurrent {
                        Image(systemName: FouleeIcon.check)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(FouleeColor.ink)
                            // The selected trait says it.
                            .accessibilityHidden(true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(rowLabel)
            .accessibilityHint(choosesSport ? Text("Choisit ce sport pour ta prochaine séance") : Text(verbatim: ""))
            .accessibilityAddTraits(isCurrent ? [.isSelected] : [])
            RoundActionButton(
                label: startsOnWatch ? "Démarrer \(sport.label) sur ta montre" : "Démarrer \(sport.label)",
                systemImage: startsOnWatch ? FouleeIcon.watch : FouleeIcon.play,
                role: isCurrent ? .start : .ink,
                action: start
            )
        }
    }

    /// What the row does, with « bêta » after the name of a sport that has
    /// the badge.
    private var rowLabel: Text {
        let name = sport.sport.isBeta ? BetaMark.spoken(sport.label) : sport.label
        return choosesSport ? Text("Choisir \(name)") : Text("Démarrer \(name) sur ta montre")
    }

    /// The sport's glyph on a wash of its colour, as everywhere it is drawn.
    private var tile: some View {
        RoundedRectangle(cornerRadius: FouleeRadius.chip, style: .continuous)
            .fill(sport.tint.opacity(0.18))
            .frame(width: 48, height: 48)
            .overlay {
                Image(systemName: sport.icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(sport.labelTint)
            }
            .accessibilityHidden(true)
    }
}

#Preview {
    SportPickerSheet(
        sections: SportChoice.sections(favorites: [.running, .walking, .cycling], on: .phone),
        current: .running,
        canStartOnWatch: false,
        onFinish: { _ in }
    )
}
