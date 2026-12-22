import FouleeDesignSystem
import SwiftUI

/// First onboarding screen — brand logo + tagline + 3 value bullets +
/// "Commencer" CTA. Foulée is local-only (HealthKit + on-device
/// preferences), so there's no account step.
struct OnboardingWelcomeView: View {
    var onContinue: () -> Void

    /// Every sport, the watch, the goal (#923): what the app does today, not
    /// the lunchtime walk it started as. The figures stay neutral, and the
    /// watch line names no brand: Garmin records too (ADR 0009). The iPhone
    /// comes first (#1314): it records on its own, no watch needed.
    private let bullets: [(icon: String, text: LocalizedStringResource)] = [
        (FouleeIcon.mixedCardio, "Chaque sport compte pour tes jours d'affilée"),
        (FouleeIcon.phone, "Ton iPhone ou ta montre enregistre tes séances"),
        (FouleeIcon.target, "Un objectif simple, pas un score")
    ]

    /// Centred when it fits, scrolling when it does not — the same shape as
    /// the three steps after it, with the button pinned below.
    ///
    /// It used to be one fixed column with a 76 pt top margin. On an iPhone SE
    /// the column ran a few points taller than the screen, and SwiftUI made
    /// up the difference by squeezing the texts onto one line each:
    /// « Bouge un peu,… », « Un objectif simple, pas un… ». A scroll view gives
    /// the texts all the height they ask for, so nothing is ever truncated —
    /// at any screen size or text size.
    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        Spacer(minLength: 24)
                        appIcon
                        heading
                        featureCard
                        Spacer(minLength: 24)
                    }
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            footer
                .padding(.top, 16)
        }
        .screenColumn(gutter: 24)
        .padding(.bottom, 32)
    }

    /// The redesign's Encre card in small (#1417), its spark in Piste: the
    /// colours of the home's goal card and its « Démarrer ».
    private var appIcon: some View {
        ZStack {
            RoundedRectangle(cornerRadius: FouleeRadius.hero, style: .continuous)
                .fill(FouleeColor.inkSurface)
                .frame(width: 110, height: 110)
                .shadow(color: FouleeColor.inkSurface.opacity(0.25), radius: 24, x: 0, y: 14)
                .rotationEffect(.degrees(-2))
            Image(systemName: FouleeIcon.sparkle)
                .font(.system(size: 56, weight: .bold))
                .foregroundStyle(FouleeColor.action)
        }
        .accessibilityHidden(true)
    }

    private var heading: some View {
        VStack(spacing: 8) {
            Text("Foulée")
                .kerning(-1)
                .scaledDisplayFont(size: 44)
                .accessibilityAddTraits(.isHeader)
            Text("Bouge un peu,\nchaque jour.")
                .font(FouleeFont.lead)
                .foregroundStyle(FouleeColor.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 32)
    }

    private var featureCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(bullets.enumerated()), id: \.offset) { _, entry in
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: FouleeRadius.chip, style: .continuous)
                        .fill(FouleeColor.accentMid.opacity(0.15))
                        .frame(width: 36, height: 36)
                        .overlay {
                            Image(systemName: entry.icon)
                                .font(.system(size: 20))
                                .foregroundStyle(FouleeColor.accentMid)
                        }
                        .accessibilityHidden(true)
                    // Wraps rather than truncates: on an iPhone SE « Un
                    // objectif simple, pas un score » is wider than the row,
                    // and without this the row kept it on one line, cut.
                    Text(entry.text)
                        .font(FouleeFont.body)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 10)
                // One line, one element: the figure is decoration.
                .accessibilityElement(children: .combine)
            }
        }
        .padding(18)
        .fouleeGlass()
        .padding(.top, 32)
    }

    private var footer: some View {
        PrimaryButton(title: "Commencer", systemIcon: nil, action: onContinue)
    }
}
