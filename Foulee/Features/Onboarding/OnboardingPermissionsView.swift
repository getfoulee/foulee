import Dependencies
import FouleeDesignSystem
import SwiftUI

/// Last onboarding screen — Santé, then the watch (#925): the Apple Watch
/// app and what it does, the Garmin guide, and the iPhone on its own.
///
/// Santé alone is asked here: nothing works without it. The position is asked
/// at the first outing that draws a route, the notifications after the first
/// session (#757): a prompt the person can judge, at the moment it serves.
struct OnboardingPermissionsView: View {
    var onFinish: () -> Void

    @Dependency(\.healthMetrics) private var healthMetrics

    // periphery:ignore - read only through `$` bindings. Since Xcode 27,
    // `@State` is a macro and Periphery 3.8 no longer counts the projected
    // value as a use of the property (issue #404).
    @State private var healthGranted = false
    @State private var isShowingGarminGuide = false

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
        .sheet(isPresented: $isShowingGarminGuide) {
            GarminSetupSheet { isShowingGarminGuide = false }
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 12) {
            PermissionRow(
                systemIcon: FouleeIcon.heart,
                color: FouleeColor.danger,
                title: "Santé (HealthKit)",
                subtitle: "Pas, distance, calories",
                isOn: $healthGranted,
                request: requestHealth
            )
            Text("TA MONTRE")
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(1)
                .padding(.top, 12)
            appleWatch
            // A Garmin user's setup happens in Garmin Connect: the guide is
            // offered right where the watch question comes up.
            GarminSetupLink { isShowingGarminGuide = true }
                .padding(14)
                .fouleeGlass(cornerRadius: 18)
            Text("Pas de montre ? Ton iPhone enregistre tes séances tout seul.")
                .font(FouleeFont.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// Nothing to switch on: the watch app installs with the iPhone's, and
    /// a decorative toggle that did nothing stood here until #925.
    private var appleWatch: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(FouleeColor.accentMid.opacity(0.15))
                .frame(width: 40, height: 40)
                .overlay {
                    Image(systemName: FouleeIcon.watch)
                        .font(.system(size: 22))
                        .foregroundStyle(FouleeColor.accentMid)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Apple Watch").font(FouleeFont.headline)
                Text("Foulée s'y installe : démarre tes séances au poignet, ton iPhone les suit.")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .fouleeGlass(cornerRadius: 18)
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 20) {
            hint
            PrimaryButton(title: "Terminer l'installation", systemIcon: nil, action: onFinish)
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Connectons\nSanté & ta montre")
                .scaledSystemFont(size: 30, weight: .bold)
                .lineSpacing(2)
                .accessibilityAddTraits(.isHeader)
            // No "uniquement": the very next tap shows a Santé sheet listing
            // seven types (`LiveHealthStore`), so the narrowing was false.
            // The half that carries the reassurance is the second sentence.
            Text("Foulée lit tes pas, tes sorties et quelques mesures de ta journée.\nAucune donnée n'est partagée.")
                .font(FouleeFont.body)
                .foregroundStyle(.secondary)
        }
    }

    private var hint: some View {
        HStack(spacing: 8) {
            Image(systemName: FouleeIcon.sparkle)
                .scaledSystemFont(size: 14)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("La position et les notifications te seront demandées au moment où elles servent.")
                .font(FouleeFont.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func requestHealth() async -> Bool {
        let granted = (try? await healthMetrics.requestAuthorization()) ?? false
        return granted
    }
}

private struct PermissionRow: View {
    var systemIcon: String
    var color: Color
    var title: LocalizedStringResource
    var subtitle: LocalizedStringResource
    @Binding var isOn: Bool
    var request: () async -> Bool

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(color.opacity(0.15))
                .frame(width: 40, height: 40)
                .overlay {
                    Image(systemName: systemIcon)
                        .font(.system(size: 22))
                        .foregroundStyle(color)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(FouleeFont.headline)
                Text(subtitle).font(FouleeFont.footnote).foregroundStyle(.secondary)
            }
            // Read once, as the switch's name and hint: an unlabelled switch
            // was announced as « interrupteur » and nothing else.
            .accessibilityHidden(true)
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .accessibilityLabel(Text(title))
                .accessibilityHint(Text(subtitle))
                .tint(FouleeColor.success)
                .onChange(of: isOn) { _, new in
                    guard new else { return }
                    Task {
                        let granted = await request()
                        if !granted { isOn = false }
                    }
                }
        }
        .padding(14)
        .fouleeGlass(cornerRadius: 18)
    }
}
