import FouleeDesignSystem
import SwiftUI

/// Said once, before iOS asks for the position (#1314): at the first outing
/// that draws a route, the only system sheet left at the moment of leaving.
/// Everything else is asked at the onboarding.
struct LocationNoticeView: View {
    var onContinue: () -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: FouleeIcon.location)
                        .scaledSystemFont(size: 34, weight: .semibold)
                        .foregroundStyle(FouleeColor.accentMid)
                        .frame(width: 76, height: 76)
                        .background(FouleeColor.accentMid.opacity(0.15), in: Circle())
                        .accessibilityHidden(true)
                    Text("Ta position")
                        .font(FouleeFont.title2)
                        .accessibilityAddTraits(.isHeader)
                    Text("Elle trace ton parcours sur la carte. iOS va te la demander ; sans elle, ta sortie compte quand même.")
                        .font(FouleeFont.body)
                        .foregroundStyle(FouleeColor.secondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 80)
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 12) {
                PrimaryButton(title: "Continuer", systemIcon: nil, action: onContinue)
                SecondaryButton(title: "Annuler", systemIcon: nil, action: onCancel)
            }
            .padding(.bottom, 40)
        }
        .screenColumn(gutter: 24)
    }
}

#Preview { LocationNoticeView(onContinue: {}, onCancel: {}) }
