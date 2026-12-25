import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Autre sport » (issues #224, #743): the favourites first, then every other
/// sport the watch records. Choosing one starts it.
///
/// A full screen, not an extra control on the home: each sport gets the full
/// width of the watch, stacked, with nothing else on screen to mis-hit, and
/// the crown scrolls it at the largest Dynamic Type sizes.
///
/// It closes with the system's own button (ADR 0008): `.cancellationAction`,
/// in the top corner every watchOS sheet keeps it, taking none of the
/// answers' room.
///
/// Answering starts the session at once; a sport tapped by mistake is
/// dropped with « Annuler la séance » on the controls page (#1047).
struct WatchActivityChoiceView: View {
    var sections: SportChoice.Sections
    /// The sport « Démarrer » starts now, marked.
    var current: SessionActivity
    /// The sport chosen is starting (#1322): the picker stays, disabled, so
    /// the home does not come back as if nothing had been chosen.
    var isStarting = false
    var onChoose: (SessionActivity) -> Void
    /// The sport chosen with « Intervalles » on (#880): its plan comes first.
    var onChooseIntervals: (SessionActivity) -> Void = { _ in }
    /// The routines prepared on the iPhone (#884), offered first.
    var routines: [Routine] = []
    var onChooseRoutine: (Routine) -> Void = { _ in }
    /// The interval plans last started on the wrist: one tap starts the
    /// sport with its plan again, where the toggle, the sport and the plan's
    /// « Démarrer » took three.
    var lastIntervals: [SavedIntervals] = []
    var onRepeatIntervals: (SavedIntervals) -> Void = { _ in }
    var onCancel: () -> Void

    @State private var withIntervals = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    header
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.7)
                        .padding(.bottom, 2)
                        .accessibilityAddTraits(.isHeader)
                    if !routines.isEmpty {
                        sectionTitle("Routines")
                        ForEach(routines) { routine in
                            Button { onChooseRoutine(routine) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Label(routine.name, systemImage: routine.activity.icon)
                                        .font(.headline)
                                        .lineLimit(2)
                                    Text(routine.summary())
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .tint(routine.activity.tint)
                        }
                    }
                    if !lastIntervals.isEmpty {
                        sectionTitle("Derniers intervalles")
                        ForEach(lastIntervals) { saved in
                            WatchLastIntervalsButton(saved: saved) { onRepeatIntervals(saved) }
                        }
                    }
                    if !routines.isEmpty || !lastIntervals.isEmpty {
                        sectionTitle("Séance libre")
                    }
                    // Garmin's « Intervalles » (#880): a plan before the start.
                    Toggle("Intervalles", isOn: $withIntervals)
                    rows(sections.favorites)
                    if !sections.others.isEmpty {
                        Text("Autres sports")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 4)
                            .accessibilityAddTraits(.isHeader)
                        rows(sections.others)
                    }
                }
                .padding(.horizontal, 2)
                .disabled(isStarting)
            }
            .scrollBounceBehavior(.basedOnSize)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    WatchActivityCancelButton(cancel: onCancel)
                        .disabled(isStarting)
                }
            }
        }
    }

    /// The question, or the start under way once a sport is chosen.
    @ViewBuilder private var header: some View {
        if isStarting {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                    .fixedSize()
                Text("Démarrage…")
            }
        } else {
            Text("Quel sport ?")
        }
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
            .accessibilityAddTraits(.isHeader)
    }

    /// The favourites need no title: they come first, under the question.
    private func rows(_ sports: [SessionActivity]) -> some View {
        ForEach(sports, id: \.self) { activity in
            WatchActivityChoiceButton(
                activity: activity,
                isCurrent: activity == current,
                isAvailable: Self.isAvailable(activity, withIntervals: withIntervals),
                select: {
                    if withIntervals, IntervalPlan.isOffered(to: activity.sport.descriptor) {
                        onChooseIntervals(activity)
                    } else {
                        onChoose(activity)
                    }
                }
            )
        }
    }

    /// With « Intervalles » on, the sports that have none are greyed out
    /// (#1330): a tap used to start them without intervals, in silence.
    static func isAvailable(_ activity: SessionActivity, withIntervals: Bool) -> Bool {
        !withIntervals || IntervalPlan.isOffered(to: activity.sport.descriptor)
    }
}

/// One full-width answer. Internal rather than private for the same reason as
/// the phone's `ActivityChoiceButton`: `ForEach` stores a closure instead of
/// its rows, and calling it is the only way a test can reach the tap action.
struct WatchActivityChoiceButton: View {
    var activity: SessionActivity
    var isCurrent = false
    /// `false` greys the answer out: no intervals for this sport (#1330).
    var isAvailable = true
    var select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 6) {
                Label(activity.label, systemImage: activity.icon)
                    .font(.headline)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                if activity.sport.isBeta { BetaBadge() }
            }
            .frame(maxWidth: .infinity)
        }
        .accessibilityLabel(activity.sport.isBeta ? BetaMark.spoken(activity.label) : activity.label)
        .buttonStyle(.borderedProminent)
        // The current sport in the accent colour, the others in grey: the
        // same tap starts any of them.
        .tint(isCurrent ? Color("AccentColor") : .gray)
        .disabled(!isAvailable)
        .accessibilityAddTraits(isCurrent ? [.isSelected] : [])
        .accessibilityHint(isAvailable ? Text(verbatim: "") : Text("Pas d'intervalles pour ce sport"))
    }
}

/// A sport and the interval plan last started for it: « Course », « 8 ×
/// 400 m ». A tap starts it at once, like a routine. Named so a test can
/// tap it.
struct WatchLastIntervalsButton: View {
    var saved: SavedIntervals
    var start: () -> Void

    var body: some View {
        Button(action: start) {
            VStack(alignment: .leading, spacing: 2) {
                Label(saved.activity.label, systemImage: saved.activity.icon)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(saved.plan.summary())
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .tint(saved.activity.tint)
        .accessibilityHint(Text("Démarre la séance avec ces intervalles"))
    }
}

/// The way back out, and on the watch it is the *only* one — there is no
/// navigation bar behind this screen to swipe back to. Named for the same
/// reason the answers are: wired to nothing it strands the user on a screen
/// that replaced their home.
struct WatchActivityCancelButton: View {
    var cancel: () -> Void

    var body: some View {
        Button("Annuler", systemImage: FouleeIcon.close, role: .cancel, action: cancel)
    }
}

#Preview {
    WatchActivityChoiceView(
        sections: SportChoice.sections(favorites: [.running]),
        current: .running,
        onChoose: { _ in },
        onCancel: {}
    )
}
