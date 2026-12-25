import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The reps and load of the set just done (#877), with the crown: tap a
/// figure, turn the crown, « Valider ». Filled in with the last set's, so a
/// set like the one before is one tap — and an objective with the last
/// time's (#997, #1330), never started on its own: « Prêt » stays a tap.
///
/// Nothing is mandatory: closing the sheet keeps the set as it was.
///
/// When the gym knows what the bar or the machine weighs empty (#984), the
/// crown counts the plates added, as read on the machine, and the total is
/// what is saved.
struct WatchSetEntry: View {
    /// « Valider » during the rest, « Démarrer » before a free session (#949).
    var confirmTitle: LocalizedStringKey = "Valider"
    var confirmIcon = "checkmark"
    /// « Série » for a set done, « Objectif » for one to come (#997).
    var title: LocalizedStringKey = "Série"
    /// « La dernière fois : 10 × 40 kg », under an objective (#997).
    var lastTime: String?
    var onSave: (_ reps: Int, _ loadKilograms: Double?) -> Void

    @State private var reps: Int
    @State private var load: Double
    @State private var atBodyWeight: Bool
    @State private var step: Double
    private let emptyWeight: Double?

    /// Filled in with `reps` and `loadKilograms`: the last set's, or before a
    /// free session the exercise's last (#949). No reps yet: the defaults of
    /// `equipment`.
    init(
        reps: Int?,
        loadKilograms: Double?,
        equipment: StrengthEquipment?,
        emptyWeight: Double? = nil,
        title: LocalizedStringKey = "Série",
        lastTime: String? = nil,
        confirmTitle: LocalizedStringKey = "Valider",
        confirmIcon: String = "checkmark",
        onSave: @escaping (Int, Double?) -> Void
    ) {
        self.confirmTitle = confirmTitle
        self.title = title
        self.lastTime = lastTime
        self.confirmIcon = confirmIcon
        self.onSave = onSave
        let equipment = equipment ?? .other
        _reps = State(initialValue: reps ?? StrengthEntry.defaultReps)
        self.emptyWeight = emptyWeight
        // A first set on a machine whose empty weight is known starts with
        // no plate.
        let loads = LoadScale()
        let usual = loads.defaultLoad(for: equipment)
        let load = loadKilograms ?? (reps == nil ? emptyWeight ?? usual : nil)
        _load = State(initialValue: max(load ?? emptyWeight ?? usual ?? 0, emptyWeight ?? 0))
        _atBodyWeight = State(initialValue: load == nil)
        // In the unit the load is entered in, kilograms or pounds.
        _step = State(initialValue: loads.step(for: equipment))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                // First, under the title (#1330): it says where the figures
                // filled in come from.
                if let lastTime {
                    Text("La dernière fois : \(lastTime)")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                WatchCrownNumber(
                    label: "Répétitions",
                    text: "\(reps)",
                    spoken: "\(reps)",
                    value: Binding(get: { Double(reps) }, set: { reps = Int($0.rounded()) }),
                    range: Double(StrengthEntry.repsRange.lowerBound)...Double(StrengthEntry.repsRange.upperBound),
                    step: 1
                )

                Toggle("Poids du corps", isOn: $atBodyWeight)
                if !atBodyWeight, let emptyWeight {
                    plates(on: emptyWeight)
                } else if !atBodyWeight {
                    WatchCrownNumber(
                        label: "Charge",
                        text: loadText(kilograms: load),
                        spoken: spokenLoadText(kilograms: load),
                        value: Binding(
                            get: { loads.entered(kilograms: load) },
                            set: { load = loads.kilograms(stepped: $0, by: step) }
                        ),
                        range: loads.range,
                        step: step
                    )
                }
                if !atBodyWeight {
                    stepChoice
                }
            }
        }
        // « Prêt » and « Valider » pinned (#1330, ADR 0008): they came after
        // the crown, the weights and the steps, at the end of the scroll.
        .pinnedAction {
            WatchSetConfirmButton(title: confirmTitle, icon: confirmIcon) {
                onSave(reps, atBodyWeight ? nil : load)
            }
        }
        .navigationTitle(title)
    }

    /// The scale the load is entered on: kilograms, or pounds where the
    /// region counts in them; what is saved stays in kilograms.
    private var loads: LoadScale { LoadScale() }

    /// « À vide 50 kg », the plates added with the crown, and the total.
    /// What each turn of the crown adds (#997): four buttons a thumb finds,
    /// rather than a picker too small to see, as high as « − » and « + ».
    private var stepChoice: some View {
        VStack(spacing: 2) {
            Text("Par crans de")
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack(spacing: 4) {
                ForEach(loads.steps, id: \.self) { value in
                    Button {
                        step = value
                    } label: {
                        Text(value.formatted(.number.precision(.fractionLength(0...1))))
                            .font(.body.weight(.semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .tint(value == step ? SessionActivity.strength.tint : nil)
                    .accessibilityLabel(Text(spokenLoadText(kilograms: loads.kilograms(entered: value))))
                    .accessibilityAddTraits(value == step ? .isSelected : [])
                }
            }
        }
    }

    @ViewBuilder private func plates(on emptyWeight: Double) -> some View {
        Text("À vide \(loadText(kilograms: emptyWeight))")
            .font(.footnote)
            .foregroundStyle(.secondary)
        WatchCrownNumber(
            label: "Disques ajoutés",
            text: "+ \(loadText(kilograms: max(0, load - emptyWeight)))",
            spoken: spokenLoadText(kilograms: max(0, load - emptyWeight)),
            value: Binding(
                get: { loads.entered(kilograms: max(0, load - emptyWeight)) },
                set: { load = emptyWeight + loads.kilograms(stepped: $0, by: step) }
            ),
            range: 0...loads.entered(kilograms: StrengthEntry.loadRange.upperBound - emptyWeight),
            step: step
        )
        Text("Total \(loadText(kilograms: load))")
            .font(.headline)
            .monospacedDigit()
            .accessibilityLabel(Text("Charge totale"))
            .accessibilityValue(Text(spokenLoadText(kilograms: load)))
    }
}

/// « Valider » or « Prêt », pinned below the entry (#1330). Named so a test
/// can find where the entry puts it.
struct WatchSetConfirmButton: View {
    var title: LocalizedStringKey
    var icon: String
    var save: () -> Void

    var body: some View {
        Button(title, systemImage: icon, action: save)
            .tint(SessionActivity.strength.tint)
    }
}
