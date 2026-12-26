import Dependencies
import FouleeDesignSystem
import FouleeDomain
import FouleeHealth
import SwiftUI

/// Last onboarding screen: Santé and « Mouvements et forme », then the watch
/// folded behind « J'ai une montre » (#925, #1314).
///
/// Santé and the motion are asked here, so the first outing raises no sheet
/// but the position (#1314): the position at the first outing that draws a
/// route, announced on its screen; the notifications after the first session
/// (#757). One button asks both and leaves; the rows only say where each
/// stands, « Demandé » once its sheet was shown, whatever the answer:
/// HealthKit never says whether a read was refused, so a switch turning green
/// claimed a grant nobody knew of.
struct OnboardingPermissionsView: View {
    /// False right after the screen came up: a double tap on the goal's
    /// « Continuer » lands on this button, and would raise Santé's sheet
    /// before a word of the screen was read.
    var acceptsTap: () -> Bool
    var onFinish: () -> Void

    @Dependency(\.healthMetrics) private var healthMetrics
    @Dependency(\.motionActivity) private var motionActivity
    @Dependency(\.continuousClock) private var clock
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var permissions = OnboardingPermissions()
    @State private var isFinishing = false
    @State private var isShowingGarminGuide = false
    // periphery:ignore - read only through a `$` binding. Since Xcode 27,
    // `@State` is a macro and Periphery 3.8 no longer counts the projected
    // value as a use of the property (issue #404).
    @State private var showsWatch = false

    var body: some View {
        // No "uniquement" in the subtitle: the Santé sheet lists every type
        // of `LiveHealthStore`, so the narrowing was false. The half that
        // carries the reassurance is the second sentence.
        OnboardingScaffold(
            step: .permissions,
            title: "Connectons\nSanté",
            subtitle: "Foulée lit tes pas, tes séances et quelques mesures de ta journée.\nAucune donnée n'est partagée."
        ) {
            rows
        } footer: {
            footer
        }
        .task { permissions = await .current(health: healthMetrics, motion: motionActivity) }
        .sheet(isPresented: $isShowingGarminGuide) {
            GarminSetupSheet { isShowingGarminGuide = false }
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 12) {
            PermissionRow(
                systemIcon: FouleeIcon.heart,
                color: FouleeColor.danger,
                title: "Santé",
                subtitle: """
                Lit ton activité, ton cœur, tes séances, tes parcours, ton eau et ton poids. \
                Écrit tes séances et ton eau.
                """,
                isAsked: permissions.healthAsked
            )
            PermissionRow(
                systemIcon: FouleeIcon.footsteps,
                color: MetricPalette.steps,
                title: "Mouvements et forme",
                subtitle: "Tes pas pendant une séance",
                isAsked: permissions.motionAsked
            )
            watch
                .padding(.top, 12)
        }
    }

    /// Folded (#1314): the iPhone records on its own, so the watch is a
    /// question for those who have one. Nothing to switch on for the Apple
    /// Watch — its app installs with the iPhone's (#925); a Garmin user's
    /// setup happens in Garmin Connect, so its guide is offered here.
    private var watch: some View {
        DisclosureGroup(isExpanded: $showsWatch.animation(reduceMotion ? nil : .default)) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Apple Watch").font(FouleeFont.headline)
                    Text("Foulée s'y installe : démarre tes séances au poignet, ton iPhone les suit.")
                        .font(FouleeFont.footnote)
                        .foregroundStyle(FouleeColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                GarminSetupLink { isShowingGarminGuide = true }
            }
            .padding(.top, 14)
        } label: {
            HStack(spacing: 12) {
                PermissionIcon(systemIcon: FouleeIcon.watch, color: FouleeColor.accentMid)
                Text("J'ai une montre")
                    .font(FouleeFont.headline)
                    .foregroundStyle(.primary)
            }
        }
        .tint(FouleeColor.secondaryText)
        .padding(14)
        .fouleeGlass(cornerRadius: FouleeRadius.inner)
    }

    /// « Terminer » alone when both sheets were already shown: the button
    /// then asks nothing.
    private var footer: some View {
        VStack(alignment: .leading, spacing: 20) {
            hint
            PrimaryButton(
                title: permissions.hasSomethingToAsk ? "Autoriser et terminer" : "Terminer",
                systemIcon: nil
            ) {
                guard acceptsTap() else { return }
                Task { await finish() }
            }
            .disabled(isFinishing)
            .accessibilityIdentifier(OnboardingPermissions.finishIdentifier)
        }
    }

    private var hint: some View {
        HStack(spacing: 8) {
            Image(systemName: FouleeIcon.sparkle)
                .scaledSystemFont(size: 14)
                .foregroundStyle(FouleeColor.secondaryText)
                .accessibilityHidden(true)
            Text("La position et les notifications te seront demandées au moment où elles servent.")
                .font(FouleeFont.caption)
                .foregroundStyle(FouleeColor.secondaryText)
        }
    }

    /// Asks what was not asked yet, then leaves, answered or not; one tap at
    /// a time.
    private func finish() async {
        guard !isFinishing else { return }
        isFinishing = true
        let clock = clock
        await permissions.askRemaining(health: healthMetrics, motion: motionActivity) {
            try? await clock.sleep(for: OnboardingPermissions.answerDeadline)
        }
        onFinish()
    }
}

/// A permission's figure, in its colour.
private struct PermissionIcon: View {
    var systemIcon: String
    var color: Color

    var body: some View {
        RoundedRectangle(cornerRadius: FouleeRadius.chip, style: .continuous)
            .fill(color.opacity(0.15))
            .frame(width: 40, height: 40)
            .overlay {
                Image(systemName: systemIcon)
                    .font(.system(size: 22))
                    .foregroundStyle(color)
            }
            .accessibilityHidden(true)
    }
}

/// One permission and where it stands: « À demander » until its sheet was
/// shown, « Demandé » after (#1314). Stacked at the accessibility sizes, where
/// the texts beside the figure and the state got a column too narrow to read.
private struct PermissionRow: View {
    var systemIcon: String
    var color: Color
    var title: LocalizedStringResource
    var subtitle: LocalizedStringResource
    var isAsked: Bool

    var body: some View {
        AdaptiveStack(stacked: VStackLayout(alignment: .leading, spacing: 10), regular: HStackLayout(spacing: 12)) {
            PermissionIcon(systemIcon: systemIcon, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(FouleeFont.headline)
                Text(subtitle)
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            status
        }
        .padding(14)
        .fouleeGlass(cornerRadius: FouleeRadius.inner)
        // One row, one element: the title, what it covers, where it stands.
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var status: some View {
        if isAsked {
            Label("Demandé", systemImage: FouleeIcon.check)
                .font(FouleeFont.callout.weight(.semibold))
                .foregroundStyle(ReadablePalette.greenText)
        } else {
            Text("À demander")
                .font(FouleeFont.callout.weight(.semibold))
                .foregroundStyle(FouleeColor.secondaryText)
        }
    }
}
