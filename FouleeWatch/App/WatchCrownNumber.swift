import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// A figure set at the gym (#997): large enough to read at arm's length,
/// turned with the crown, or nudged with « − » and « + » 44 pt high, big
/// enough for a gloved thumb (#1035). Reps, a load, the plates added.
struct WatchCrownNumber: View {
    let label: LocalizedStringKey
    /// The value as written: « 12 », « + 40 kg ».
    let text: String
    /// The value as VoiceOver says it.
    let spoken: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double

    var body: some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack(spacing: 4) {
                nudge("minus", by: -step)
                Text(text)
                    .scaledNumericFont(size: 30, weight: .semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .focusable()
                    .digitalCrownRotation(
                        $value,
                        from: range.lowerBound,
                        through: range.upperBound,
                        by: step,
                        sensitivity: .low,
                        isContinuous: false,
                        isHapticFeedbackEnabled: true
                    )
                nudge("plus", by: step)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(spoken))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: move(by: step)
            case .decrement: move(by: -step)
            @unknown default: break
            }
        }
    }

    private func nudge(_ symbol: String, by delta: Double) -> some View {
        Button { move(by: delta) } label: {
            Image(systemName: symbol)
                .font(.footnote.weight(.bold))
                .frame(width: 24, height: 44)
        }
        .strengthNudgeStyle()
        .disabled(delta < 0 ? value <= range.lowerBound : value >= range.upperBound)
    }

    private func move(by delta: Double) {
        value = min(max(value + delta, range.lowerBound), range.upperBound)
    }
}

extension View {
    /// The look of « − » and « + » beside a figure set at the gym (#997): a
    /// capsule in the strength colour. Also the rest's « −15 s » and
    /// « +15 s » (#1362).
    func strengthNudgeStyle() -> some View {
        buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .tint(SessionActivity.strength.tint)
    }
}
