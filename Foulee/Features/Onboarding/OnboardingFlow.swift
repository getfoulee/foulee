import Dependencies
import FouleeDesignSystem
import SwiftUI

/// 4-step onboarding container. Linear (no back nav by design — every step
/// either commits a default-acceptable value or doesn't change anything).
///
/// The activity question sits at `.activity`, right after the welcome: with no
/// way back, a decision the later screens are written around has to be taken
/// before them, not after (issue #221).
struct OnboardingFlow: View {
    @Bindable var preferences: UserPreferences
    var onFinish: () -> Void

    @Dependency(\.date) private var date

    @State private var progress = OnboardingProgress()

    private var step: OnboardingStep { progress.step }

    var body: some View {
        ZStack {
            Wallpaper()
            // The step → screen mapping lives in `OnboardingStepScreen`: from
            // in here it would sit behind `@State private var progress`, out
            // of reach of any test.
            OnboardingStepScreen(
                step: step,
                preferences: preferences,
                advance: advance,
                acceptsTap: { progress.acceptsTap(at: date.now) },
                // Just forwards: `RootView` owns the completion flag, because
                // it owns the gate that reads it. Writing it here as well —
                // as this flow did until #221's review — made two writers for
                // one boolean, and the copy that mattered was never the one
                // any test could reach.
                finish: onFinish
            )
            .id(step)
            .motionTransition(.opacity.combined(with: .move(edge: .trailing)))
        }
        .animation(.easeOut(duration: 0.25), value: step)
    }

    private func advance() {
        progress.advance(at: date.now)
    }
}

private struct OnboardingPreview: View {
    @State private var preferences = UserPreferences(
        defaults: UserDefaults(suiteName: "preview-onboarding") ?? .standard
    )
    var body: some View {
        OnboardingFlow(preferences: preferences, onFinish: {})
    }
}

#Preview("Light") { OnboardingPreview().preferredColorScheme(.light) }
#Preview("Dark") { OnboardingPreview().preferredColorScheme(.dark) }
