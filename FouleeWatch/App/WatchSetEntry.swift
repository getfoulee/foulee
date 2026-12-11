import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The reps and load of the set just done (#877), with the crown: tap a
/// figure, turn the crown, « Valider ». Filled in with the last set's, so a
/// set like the one before is one tap.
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
        let load = loadKilograms ?? (reps == nil ? emptyWeight ?? equipment.defaultLoad : nil)
        _load = State(initialValue: max(load ?? emptyWeight ?? equipment.defaultLoad ?? 0, emptyWeight ?? 0))
        _atBodyWeight = State(initialValue: load == nil)
        _step = State(initialValue: equipment.loadStep)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Stepper(value: $reps, in: StrengthEntry.repsRange) {
                    Text("\(reps)")
                        .scaledNumericFont(size: 28, weight: .semibold)
                }
                .accessibilityLabel(Text("Répétitions"))
                .accessibilityValue(Text("\(reps)"))

                Toggle("Poids du corps", isOn: $atBodyWeight)
                if !atBodyWeight, let emptyWeight {
                    plates(on: emptyWeight)
                } else if !atBodyWeight {
                    Stepper(value: $load, in: StrengthEntry.loadRange, step: step) {
                        Text(loadText(kilograms: load))
                            .scaledNumericFont(size: 22, weight: .semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .accessibilityLabel(Text("Charge"))
                    .accessibilityValue(Text(spokenLoadText(kilograms: load)))
                }
                if !atBodyWeight {
                    Picker("Pas", selection: $step) {
                        ForEach(StrengthEntry.loadSteps, id: \.self) { Text(loadText(kilograms: $0)).tag($0) }
                    }
                }
                if let lastTime {
                    Text("La dernière fois : \(lastTime)")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Button(confirmTitle, systemImage: confirmIcon) {
                    onSave(reps, atBodyWeight ? nil : load)
                }
                .tint(SessionActivity.strength.tint)
            }
        }
        .navigationTitle(title)
    }

    /// « À vide 50 kg », the plates added with the crown, and the total.
    @ViewBuilder private func plates(on emptyWeight: Double) -> some View {
        Text("À vide \(loadText(kilograms: emptyWeight))")
            .font(.footnote)
            .foregroundStyle(.secondary)
        Stepper(
            value: Binding(get: { max(0, load - emptyWeight) }, set: { load = emptyWeight + $0 }),
            in: 0...(StrengthEntry.loadRange.upperBound - emptyWeight),
            step: step
        ) {
            Text("+ \(loadText(kilograms: max(0, load - emptyWeight)))")
                .scaledNumericFont(size: 22, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .accessibilityLabel(Text("Disques ajoutés"))
        .accessibilityValue(Text(spokenLoadText(kilograms: max(0, load - emptyWeight))))
        Text("Total \(loadText(kilograms: load))")
            .font(.footnote.weight(.semibold))
            .monospacedDigit()
            .accessibilityLabel(Text("Charge totale"))
            .accessibilityValue(Text(spokenLoadText(kilograms: load)))
    }
}
