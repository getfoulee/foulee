import FouleeDesignSystem
import SwiftUI

/// One progress dot per numbered `OnboardingStep`; the active one stretches
/// into a pill. The count comes from the enum rather than a `total`
/// parameter, so a new step can't leave the dots behind (issue #221).
///
/// Drawn like the home's week (#1417): the steps behind in Encre, the
/// current one in Piste, those ahead in the quiet fill.
struct OnboardingStepIndicator: View {
    var step: OnboardingStep

    var body: some View {
        HStack(spacing: 6) {
            ForEach(OnboardingStep.numbered, id: \.self) { candidate in
                Capsule()
                    .fill(fill(for: candidate))
                    .frame(width: candidate == step ? 22 : 8, height: 8)
                    .motionAnimation(.easeOut(duration: 0.2), value: step)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Étape \(step.number) sur \(OnboardingStep.numbered.count)")
    }

    private func fill(for candidate: OnboardingStep) -> Color {
        if candidate == step { return FouleeColor.action }
        return candidate.rawValue < step.rawValue ? FouleeColor.ink : FouleeColor.controlFill
    }
}
