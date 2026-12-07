import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The reps and load of the set just done (#877), with the crown: tap a
/// figure, turn the crown, « Valider ». Filled in with the last set's, so a
/// set like the one before is one tap.
///
/// Nothing is mandatory: closing the sheet keeps the set as it was.
struct WatchSetEntry: View {
    var onSave: (_ reps: Int, _ loadKilograms: Double?) -> Void

    @State private var reps: Int
    @State private var load: Double
    @State private var atBodyWeight: Bool
    @State private var step: Double

    init(status: StrengthStatus, onSave: @escaping (Int, Double?) -> Void) {
        self.onSave = onSave
        let equipment = status.equipment ?? .other
        _reps = State(initialValue: status.reps ?? StrengthEntry.defaultReps)
        let load = status.loadKilograms ?? (status.reps == nil ? equipment.defaultLoad : nil)
        _load = State(initialValue: load ?? equipment.defaultLoad ?? 0)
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
                if !atBodyWeight {
                    Stepper(value: $load, in: StrengthEntry.loadRange, step: step) {
                        Text(loadText(kilograms: load))
                            .scaledNumericFont(size: 22, weight: .semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .accessibilityLabel(Text("Charge"))
                    .accessibilityValue(Text(spokenLoadText(kilograms: load)))
                    Picker("Pas", selection: $step) {
                        ForEach(StrengthEntry.loadSteps, id: \.self) { Text(loadText(kilograms: $0)).tag($0) }
                    }
                }
                Button("Valider", systemImage: "checkmark") {
                    onSave(reps, atBodyWeight ? nil : load)
                }
                .tint(SessionActivity.strength.tint)
            }
        }
        .navigationTitle("Série")
    }
}
