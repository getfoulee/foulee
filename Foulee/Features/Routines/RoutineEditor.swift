import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// One routine (#883): its name, then its exercises with their targets, or
/// its sport and interval plan. Pushed on the stack it is opened from (#917),
/// never a sheet on a sheet; « Annuler » stands where the back button was, so
/// leaving without saving is said, and confirmed once something was changed.
struct RoutineEditor: View {
    var onSave: (Routine) -> Void
    var onCancel: () -> Void

    @State private var routine: Routine
    private let opened: Routine

    init(routine: Routine, onSave: @escaping (Routine) -> Void, onCancel: @escaping () -> Void) {
        self.onSave = onSave
        self.onCancel = onCancel
        opened = routine
        _routine = State(initialValue: routine)
    }

    var body: some View {
        Form {
            Section("Nom") {
                TextField("Nom", text: $routine.name)
                    .onChange(of: routine.name) { _, name in
                        if name.count > Routine.nameLimit { routine.name = String(name.prefix(Routine.nameLimit)) }
                    }
            }
            switch routine.content {
            case .strength(let exercises):
                StrengthRoutineFields(exercises: Binding(
                    get: { exercises },
                    set: { routine.content = .strength($0) }
                ))
            case .intervals(let sport, let plan):
                IntervalRoutineFields(sport: sport, plan: plan) { sport, plan in
                    routine.content = .intervals(sport: sport, plan: plan)
                }
            }
        }
        .navigationTitle(routine.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .navigationBarBackButtonHidden()
        .editorCancel(hasUnsavedChanges: routine.hasUnsavedChanges(since: opened), action: onCancel)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") { onSave(routine) }
                    .disabled(routine.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}

/// The exercises of a strength routine, each with its sets, reps, load and
/// rest; reordered and deleted in place.
///
/// One section per exercise, so the list's swipe to delete and drag to
/// reorder do not exist here: each section ends with its own buttons.
private struct StrengthRoutineFields: View {
    @Binding var exercises: [RoutineExercise]
    /// The exercise whose « Supprimer » asks to be confirmed.
    @State private var deleting: RoutineExercise.ID?

    var body: some View {
        ForEach(exercises) { item in
            Section {
                fields(binding(to: item))
                actions(item)
            }
        }
        Section {
            Button("Ajouter un exercice", systemImage: FouleeIcon.add) {
                exercises.append(.added(after: exercises))
            }
        }
    }

    @ViewBuilder private func fields(_ item: Binding<RoutineExercise>) -> some View {
        let exercise = item.wrappedValue
        StrengthExercisePicker(selection: item.exercise)
        Stepper(value: item.sets, in: RoutineExercise.setsRange) {
            LabeledContent("Séries", value: "\(exercise.sets)")
        }
        Stepper(value: item.reps, in: StrengthEntry.repsRange) {
            LabeledContent("Répétitions", value: "\(exercise.reps)")
        }
        Toggle("Poids du corps", isOn: Binding(
            get: { exercise.loadKilograms == nil },
            set: {
                let equipment = equipment(exercise)
                item.wrappedValue.loadKilograms = $0 ? nil : (equipment.flatMap(loads.defaultLoad) ?? loads.fallbackLoad)
            }
        ))
        if let load = exercise.loadKilograms {
            // In kilograms or in pounds, as the region counts: stored in
            // kilograms either way.
            let step = loads.step(for: equipment(exercise), else: 2.5)
            Stepper(
                value: Binding(
                    get: { loads.entered(kilograms: load) },
                    set: { item.wrappedValue.loadKilograms = loads.kilograms(stepped: $0, by: step) }
                ),
                in: loads.range,
                step: step
            ) {
                LabeledContent("Charge", value: loadText(kilograms: load))
            }
            .accessibilityValue(Text(spokenLoadText(kilograms: load)))
        }
        Picker("Repos", selection: item.restSeconds) {
            ForEach(RestDuration.presets, id: \.seconds) { Text($0.label()).tag($0.seconds) }
        }
    }

    /// « Monter », « Descendre » and « Supprimer » on one row. Borderless, so
    /// each button takes its own tap rather than the row taking all three.
    /// Deleting asks first: the exercise goes with its sets, reps and load.
    private func actions(_ item: RoutineExercise) -> some View {
        HStack(spacing: 24) {
            actionButton("Monter", icon: FouleeIcon.up) { exercises.move(id: item.id, by: -1) }
                .disabled(!exercises.canMove(id: item.id, by: -1))
            actionButton("Descendre", icon: FouleeIcon.down) { exercises.move(id: item.id, by: 1) }
                .disabled(!exercises.canMove(id: item.id, by: 1))
            Spacer()
            actionButton("Supprimer", icon: FouleeIcon.delete, role: .destructive) { deleting = item.id }
                .confirmationDialog(
                    "Supprimer l'exercice ?",
                    isPresented: Binding(get: { deleting == item.id }, set: { if !$0 { deleting = nil } }),
                    titleVisibility: .visible
                ) {
                    Button("Supprimer", role: .destructive) { exercises.remove(id: item.id) }
                    Button("Garder", role: .cancel) {}
                }
        }
        .buttonStyle(.borderless)
    }

    /// A symbol of about 20 pt under a 44 pt touch area.
    private func actionButton(
        _ title: LocalizedStringKey,
        icon: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            Label(title, systemImage: icon)
                .labelStyle(.iconOnly)
                .frame(minWidth: 20, minHeight: 20)
                .touchTarget(drawn: 20)
        }
    }

    /// Writes to the exercise by its identity: a write that arrives after it
    /// was deleted changes nothing.
    private func binding(to item: RoutineExercise) -> Binding<RoutineExercise> {
        Binding { item } set: { exercises.update($0) }
    }

    private var loads: LoadScale { LoadScale() }

    private func equipment(_ item: RoutineExercise) -> StrengthEquipment? {
        StrengthCatalog.exercise(item.exercise)?.equipment
    }
}

/// The catalogue's exercises by main muscle, pushed: a routine's exercise,
/// a gym's machine (#983).
struct StrengthExercisePicker: View {
    @Binding var selection: StrengthExerciseID

    var body: some View {
        Picker("Exercice", selection: $selection) {
            ForEach(StrengthMuscleGroup.allCases, id: \.self) { group in
                Section(group.label) {
                    ForEach(StrengthCatalog.all.filter { $0.muscles.first == group }) { exercise in
                        Text(exercise.name).tag(exercise.id)
                    }
                }
            }
        }
        .pickerStyle(.navigationLink)
    }
}

/// The sport and the plan of an interval routine.
private struct IntervalRoutineFields: View {
    let sport: SportID
    let plan: IntervalPlan
    var onChange: (SportID, IntervalPlan) -> Void

    private var sports: [SportID] {
        SportID.allCases.filter { IntervalPlan.isOffered(to: $0.descriptor) }
    }

    var body: some View {
        Section {
            Picker("Sport", selection: Binding(get: { sport }, set: { change(sport: $0) })) {
                ForEach(sports, id: \.self) { Text($0.descriptor.label).tag($0) }
            }
            Stepper(value: Binding(get: { plan.repeats }, set: { update { $0.repeats = $1 }($0) }), in: IntervalPlan.repeatRange) {
                LabeledContent("Répétitions", value: "\(plan.repeats)")
            }
        }
        goal(.warmUp, plan.warmUp) { update { $0.warmUp = $1 }($0) }
        goal(.work, plan.work) { update { $0.work = $1 ?? .open }($0) }
        goal(.recovery, plan.recovery) { update { $0.recovery = $1 }($0) }
        goal(.coolDown, plan.coolDown) { update { $0.coolDown = $1 }($0) }
    }

    private func update<Value>(_ apply: @escaping (inout IntervalPlan, Value) -> Void) -> (Value) -> Void {
        { value in
            var changed = plan
            apply(&changed, value)
            onChange(sport, changed)
        }
    }

    /// A sport without a distance cannot keep a distance goal.
    private func change(sport new: SportID) {
        var changed = plan
        if !changed.isAllowed(for: new.descriptor) {
            func strip(_ goal: IntervalPlan.Goal?) -> IntervalPlan.Goal? {
                if case .distance? = goal { return .time(60) }
                return goal
            }
            changed.warmUp = strip(changed.warmUp)
            changed.work = strip(changed.work) ?? .time(60)
            changed.recovery = strip(changed.recovery)
            changed.coolDown = strip(changed.coolDown)
        }
        onChange(new, changed)
    }

    private func goal(
        _ kind: IntervalStep.Kind,
        _ goal: IntervalPlan.Goal?,
        set: @escaping (IntervalPlan.Goal?) -> Void
    ) -> some View {
        IntervalGoalSection(
            kind: kind,
            goal: goal,
            isOptional: kind != .work,
            allowsDistance: sport.descriptor.measuresDistance,
            set: set
        )
    }
}

/// One step's goal on the iPhone: none, a time, a distance or open.
private struct IntervalGoalSection: View {
    let kind: IntervalStep.Kind
    let goal: IntervalPlan.Goal?
    let isOptional: Bool
    let allowsDistance: Bool
    var set: (IntervalPlan.Goal?) -> Void

    private enum Choice: Hashable { case none, time, distance, open }

    private var choice: Choice {
        switch goal {
        case nil: .none
        case .time?: .time
        case .distance?: .distance
        case .open?: .open
        }
    }

    var body: some View {
        Section(kind.label) {
            Picker("Fin de l'étape", selection: Binding(get: { choice }, set: { pick($0) })) {
                if isOptional { Text("Aucun").tag(Choice.none) }
                Text("Durée").tag(Choice.time)
                if allowsDistance { Text("Distance").tag(Choice.distance) }
                Text("Ouvert").tag(Choice.open)
            }
            switch goal {
            case .time(let seconds)?:
                Stepper(
                    value: Binding(get: { seconds }, set: { set(.time($0)) }),
                    in: IntervalPlan.Goal.timeRange,
                    step: IntervalPlan.Goal.timeStep
                ) {
                    LabeledContent("Durée", value: shortDurationText(seconds: seconds))
                }
                .accessibilityValue(Text(spokenDurationText(seconds: seconds)))
            case .distance(let meters)?:
                Stepper(
                    value: Binding(get: { meters }, set: { set(.distance(meters: $0)) }),
                    in: IntervalPlan.Goal.distanceRange,
                    step: IntervalPlan.Goal.distanceStep
                ) {
                    LabeledContent("Distance", value: IntervalPlan.Goal.distance(meters: meters).label())
                }
                // A goal is entered and written in metres, in every region.
                .accessibilityValue(Text(spokenDistanceText(km: meters / 1_000, units: .metric)))
            case .open?, nil:
                EmptyView()
            }
        }
    }

    private func pick(_ choice: Choice) {
        switch choice {
        case .none: set(nil)
        case .time: set(.time(60))
        case .distance: set(.distance(meters: 400))
        case .open: set(.open)
        }
    }
}
