import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The intervals of the session about to start (#880): the last plan of the
/// sport, each step changed in its own screen, and « Démarrer » pinned below.
struct WatchIntervalPlanView: View {
    let activity: SessionActivity
    var onStart: (IntervalPlan) -> Void
    var onCancel: () -> Void

    @State private var plan: IntervalPlan

    init(activity: SessionActivity, plan: IntervalPlan, onStart: @escaping (IntervalPlan) -> Void, onCancel: @escaping () -> Void) {
        self.activity = activity
        self.onStart = onStart
        self.onCancel = onCancel
        _plan = State(initialValue: plan)
    }

    private var allowsDistance: Bool {
        activity.sport.descriptor.capabilities.contains(.distance)
    }

    var body: some View {
        NavigationStack {
            List {
                goalRow(.warmUp, goal: $plan.warmUp)
                goalRow(.work, goal: Binding($plan.work))
                goalRow(.recovery, goal: $plan.recovery)
                Stepper(value: $plan.repeats, in: IntervalPlan.repeatRange) {
                    Text("× \(plan.repeats)")
                        .monospacedDigit()
                }
                .accessibilityLabel(Text("Répétitions"))
                .accessibilityValue(Text("\(plan.repeats)"))
                goalRow(.coolDown, goal: $plan.coolDown)
            }
            // « Démarrer » pinned (#1330, ADR 0008): it was the list's last
            // row, under five steps.
            .pinnedAction {
                Button("Démarrer", systemImage: FouleeIcon.play) { onStart(plan) }
                    .tint(activity.tint)
            }
            .navigationTitle("Intervalles")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    WatchActivityCancelButton(cancel: onCancel)
                }
            }
        }
    }

    private func goalRow(_ kind: IntervalStep.Kind, goal: Binding<IntervalPlan.Goal?>) -> some View {
        NavigationLink {
            WatchIntervalGoalEditor(
                kind: kind,
                goal: goal,
                isOptional: kind != .work,
                allowsDistance: allowsDistance
            )
        } label: {
            VStack(alignment: .leading) {
                Text(kind.label)
                    .foregroundStyle(kind.tint)
                Text(goal.wrappedValue?.label() ?? String(localized: "Aucun"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// One step's goal (#880): a time, a distance, open, or none for a step that
/// can be left out. The value moves with the crown.
struct WatchIntervalGoalEditor: View {
    let kind: IntervalStep.Kind
    @Binding var goal: IntervalPlan.Goal?
    let isOptional: Bool
    let allowsDistance: Bool

    private enum Choice: Hashable {
        case none, time, distance, open
    }

    private var choice: Binding<Choice> {
        Binding {
            switch goal {
            case nil: .none
            case .time?: .time
            case .distance?: .distance
            case .open?: .open
            }
        } set: { choice in
            switch choice {
            case .none: goal = nil
            case .time: goal = .time(60)
            case .distance: goal = .distance(meters: 400)
            case .open: goal = .open
            }
        }
    }

    var body: some View {
        List {
            Picker("Fin de l'étape", selection: choice) {
                if isOptional { Text("Aucun").tag(Choice.none) }
                Text("Durée").tag(Choice.time)
                if allowsDistance { Text("Distance").tag(Choice.distance) }
                Text("Ouvert").tag(Choice.open)
            }
            switch goal {
            case .time(let seconds)?:
                Stepper(value: timeBinding(seconds), in: IntervalPlan.Goal.timeRange, step: IntervalPlan.Goal.timeStep) {
                    Text(shortDurationText(seconds: seconds)).monospacedDigit()
                }
                .accessibilityValue(Text(spokenDurationText(seconds: seconds)))
            case .distance(let meters)?:
                Stepper(value: distanceBinding(meters), in: IntervalPlan.Goal.distanceRange, step: IntervalPlan.Goal.distanceStep) {
                    Text(IntervalPlan.Goal.distance(meters: meters).label()).monospacedDigit()
                }
                // A goal is entered and written in metres, in every region.
                .accessibilityValue(Text(spokenDistanceText(km: meters / 1_000, units: .metric)))
            case .open?:
                Text("Tu passes à la suite avec « Suivant ».")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            case nil:
                EmptyView()
            }
        }
        .navigationTitle(kind.label)
    }

    private func timeBinding(_ seconds: TimeInterval) -> Binding<TimeInterval> {
        Binding { seconds } set: { goal = .time($0) }
    }

    private func distanceBinding(_ meters: Double) -> Binding<Double> {
        Binding { meters } set: { goal = .distance(meters: $0) }
    }
}
