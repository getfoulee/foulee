import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Autre sport » (issue #743): the favourites first, then every other sport
/// Foulée records. Choosing one starts it on the iPhone, as on the watch
/// (#916); the session screen offers « Annuler » for its first seconds.
struct SportPickerSheet: View {
    var sections: SportChoice.Sections
    /// The sport « Démarrer » starts now, checked.
    var current: SessionActivity
    var onChoose: (SessionActivity) -> Void
    var onClose: () -> Void

    /// The routines, first as on the watch (#917). Read when the sheet opens.
    @State private var routines = RoutineStore()
    @State private var editing: Routine?

    var body: some View {
        // A stack so a routine opens its editor by a push, not a sheet on the
        // sheet (#917); its bar only shows once something is pushed.
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SheetHeader(eyebrow: "Démarrer", title: "Quel sport ?")
                    routineGroup
                    group("Favoris", sports: sections.favorites)
                    group("Autres sports", sports: sections.others)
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

    /// « Routines » (#917): each opens in its editor, and a new one is one tap
    /// away. Run on the watch, which guides them set by set.
    private var routineGroup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Routines")
                .font(FouleeFont.headline)
                .accessibilityAddTraits(.isHeader)
            ForEach(routines.routines) { routine in
                Button { editing = routine } label: {
                    RoutineRow(routine: routine)
                        .padding(12)
                        .fouleeGlass(cornerRadius: 16)
                }
                .buttonStyle(.pressable)
                .accessibilityHint("Ouvre la routine")
            }
            NewRoutineButtons { editing = $0 }
                .font(FouleeFont.callout.weight(.semibold))
                .foregroundStyle(ReadablePalette.purpleText)
                .frame(minHeight: 44)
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
                    SportPickerRow(sport: sport, isCurrent: sport == current) { onChoose(sport) }
                }
            }
        }
    }
}

/// The way to another sport than the last one (#743): one line under the
/// home's buttons, so the usual sport stays one tap away.
struct OtherSportButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Autre sport", systemImage: FouleeIcon.otherSport)
                .font(FouleeFont.callout.weight(.semibold))
                .foregroundStyle(ReadablePalette.purpleText)
                .frame(maxWidth: .infinity, minHeight: 44)
                // The whole line takes the tap, not only the glyphs: a plain
                // button hit-tests its content, which left a thin target.
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(TodayAccessibility.otherSport)
    }
}

/// One sport. Internal so a test can reach its tap through the `ForEach`.
struct SportPickerRow: View {
    var sport: SessionActivity
    var isCurrent: Bool
    var select: () -> Void

    var body: some View {
        ChoiceRow(
            title: Text(verbatim: sport.label),
            subtitle: nil,
            systemIcon: sport.icon,
            isSelected: isCurrent,
            select: select
        )
        .accessibilityHint(Text("Démarre une séance de ce sport"))
    }
}

#Preview {
    SportPickerSheet(
        sections: SportChoice.sections(favorites: [.running]),
        current: .running,
        onChoose: { _ in },
        onClose: {}
    )
}
