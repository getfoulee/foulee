import Dependencies
import FouleeDesignSystem
import FouleeDomain
import FouleeHealth
import SwiftUI

/// Last onboarding screen — Santé and « Mouvements et forme », then the watch
/// folded behind « J'ai une montre » (#925, #1314).
///
/// Santé and the motion are asked here, so the first outing raises no sheet
/// but the position (#1314): the position at the first outing that draws a
/// route, announced on its screen; the notifications after the first session
/// (#757). Each row's button says « Demandé » once asked, whatever the answer:
/// HealthKit never says whether a read was refused, so a switch turning green
/// claimed a grant nobody knew of. « Terminer l'installation » asks what was
/// not asked yet.
struct OnboardingPermissionsView: View {
    var onFinish: () -> Void

    @Dependency(\.healthMetrics) private var healthMetrics
    @Dependency(\.motionActivity) private var motionActivity
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var healthAsked = false
    @State private var motionAsked = false
    @State private var isFinishing = false
    @State private var isShowingGarminGuide = false
    // periphery:ignore - read only through a `$` binding. Since Xcode 27,
    // `@State` is a macro and Periphery 3.8 no longer counts the projected
    // value as a use of the property (issue #404).
    @State private var showsWatch = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // The rows plus the heading do not fit a fixed stack —
            // they clipped the title and the button at larger Dynamic Type
            // sizes. Scroll the rows, keep the CTA pinned to the bottom.
            ScrollView {
                FouleeGlassGroup {
                    VStack(alignment: .leading, spacing: 28) {
                        OnboardingStepIndicator(step: .permissions)
                            .frame(maxWidth: .infinity)
                        heading
                        rows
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
        .task { motionAsked = motionActivity.access() != .notDetermined }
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
                subtitle: "Pas, distance, calories",
                askLabel: "Autoriser Santé",
                isAsked: healthAsked,
                ask: askHealth
            )
            PermissionRow(
                systemIcon: FouleeIcon.footsteps,
                color: MetricPalette.steps,
                title: "Mouvements et forme",
                subtitle: "Tes pas pendant une séance",
                askLabel: "Autoriser Mouvements et forme",
                isAsked: motionAsked,
                ask: askMotion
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

    private var footer: some View {
        VStack(alignment: .leading, spacing: 20) {
            hint
            PrimaryButton(title: "Terminer l'installation", systemIcon: nil) {
                Task { await finish() }
            }
            .disabled(isFinishing)
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Connectons\nSanté")
                .scaledSystemFont(size: 30, weight: .bold)
                .lineSpacing(2)
                .accessibilityAddTraits(.isHeader)
            // No "uniquement": the very next tap shows a Santé sheet listing
            // seven types (`LiveHealthStore`), so the narrowing was false.
            // The half that carries the reassurance is the second sentence.
            Text("Foulée lit tes pas, tes séances et quelques mesures de ta journée.\nAucune donnée n'est partagée.")
                .font(FouleeFont.body)
                .foregroundStyle(FouleeColor.secondaryText)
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

    /// Asks what was not asked yet, then leaves; one tap at a time.
    private func finish() async {
        guard !isFinishing else { return }
        isFinishing = true
        if !healthAsked { await askHealth() }
        if !motionAsked { await askMotion() }
        onFinish()
    }

    /// « Demandé » once the sheet was shown, granted or not: the system tells
    /// nothing more. A sheet that could not show still leaves it asked — the
    /// home asks Santé again at its launch (`TodayStore.bootstrap`).
    private func askHealth() async {
        _ = await FouleeLog.session.fallback("autorisation Santé à l'installation") {
            try await healthMetrics.requestSetupAuthorization()
        }
        healthAsked = true
    }

    private func askMotion() async {
        _ = await motionActivity.requestAccess()
        motionAsked = true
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

/// One permission: « Autoriser » until asked, « Demandé » after (#1314).
private struct PermissionRow: View {
    var systemIcon: String
    var color: Color
    var title: LocalizedStringResource
    var subtitle: LocalizedStringResource
    /// The button's spoken name: « Autoriser » alone says not what.
    var askLabel: LocalizedStringResource
    var isAsked: Bool
    var ask: () async -> Void

    var body: some View {
        HStack(spacing: 12) {
            PermissionIcon(systemIcon: systemIcon, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(FouleeFont.headline)
                Text(subtitle)
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            status
        }
        .padding(14)
        .fouleeGlass(cornerRadius: FouleeRadius.inner)
    }

    @ViewBuilder
    private var status: some View {
        if isAsked {
            Label("Demandé", systemImage: FouleeIcon.check)
                .font(FouleeFont.callout.weight(.semibold))
                .foregroundStyle(ReadablePalette.greenText)
                .accessibilityLabel(Text("\(Text(title)) : demandé"))
        } else {
            Button {
                Task { await ask() }
            } label: {
                Text("Autoriser")
                    .font(FouleeFont.callout.weight(.semibold))
                    .foregroundStyle(FouleeColor.onAction)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(FouleeColor.buttonGradient, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(Text(askLabel))
            .accessibilityHint(Text(subtitle))
        }
    }
}
