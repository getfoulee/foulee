import FouleeDesignSystem
import SwiftUI

/// Réglages and outing merges back to zero, everywhere iCloud carries them,
/// then the onboarding again (issue #618). At the foot of À propos since
/// #1315, so that the home keeps eight rows.
struct SettingsResetSection: View {
    @Bindable var preferences: UserPreferences
    /// Closes Réglages, for the onboarding to show.
    let onReset: () -> Void

    @State private var isConfirming = false

    var body: some View {
        GlassSection(footer: "Tes données Santé ne sont pas touchées.") {
            Button { isConfirming = true } label: {
                SettingsRow(
                    icon: FouleeIcon.reset,
                    tint: FouleeColor.danger,
                    title: "Réinitialiser Foulée",
                    summary: String(localized: "Remet les réglages par défaut")
                )
            }
            .buttonStyle(.pressable)
        }
        .confirmationDialog(
            "Réinitialiser Foulée ?",
            isPresented: $isConfirming,
            titleVisibility: .visible
        ) {
            Button("Réinitialiser", role: .destructive) {
                preferences.reset()
                onReset()
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text(Self.message)
        }
    }

    private static let message: LocalizedStringResource = """
        Tes réglages reviennent à zéro et tes séances fusionnées sont séparées, \
        sur cet iPhone et tes autres appareils. Tes données Santé restent intactes.
        """
}
