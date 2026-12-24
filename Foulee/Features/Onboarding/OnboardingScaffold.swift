import FouleeDesignSystem
import SwiftUI

/// The frame of every onboarding screen after the welcome: the step's dots,
/// the heading and the screen's content scroll, the footer stays pinned.
///
/// Scrolled because a heading and its rows outgrow an iPhone SE, all the more
/// at the larger Dynamic Type sizes: as a fixed stack the title was clipped
/// and the button slid off the bottom.
struct OnboardingScaffold<Content: View, Footer: View>: View {
    var step: OnboardingStep
    var title: LocalizedStringResource
    var subtitle: LocalizedStringResource
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ScrollView {
                FouleeGlassGroup {
                    VStack(alignment: .leading, spacing: 28) {
                        OnboardingStepIndicator(step: step)
                            .frame(maxWidth: .infinity)
                        heading
                        content
                    }
                    .screenColumn(gutter: 24)
                    .padding(.top, 70)
                    .padding(.bottom, 8)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            footer
                .screenColumn(gutter: 24)
                .padding(.bottom, 36)
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(FouleeFont.largeTitle)
                .lineSpacing(2)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(FouleeFont.body)
                .foregroundStyle(FouleeColor.secondaryText)
        }
    }
}
