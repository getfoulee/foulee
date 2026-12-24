import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The Hydratation settings page — the on/off toggle and, when on, the daily
/// goal, the glass size and the reminders.
struct HydrationSettingsContent: View {
    @Bindable var preferences: UserPreferences

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsToggle(
                "Suivi d'hydratation",
                detail: "Une carte sur l'accueil et un bouton « J'ai bu ». L'eau est enregistrée dans Santé.",
                tint: FouleeColor.water,
                isOn: $preferences.hydrationEnabled
            )
            if preferences.hydrationEnabled {
                SettingsField("Objectif quotidien") {
                    SettingsSlider(
                        title: "Objectif quotidien",
                        value: $preferences.hydrationGoalML,
                        range: 1_000...4_000,
                        step: 200,
                        tint: FouleeColor.water
                    ) { "\(litres($0)) L" }
                }
                SettingsField("Taille d'un verre", footer: "Chaque « J'ai bu » ajoute un verre.") {
                    // Ten sizes rather than a slider's 46 notches.
                    Stepper(
                        onIncrement: glassStep(increasing: true),
                        onDecrement: glassStep(increasing: false)
                    ) {
                        Text("\(preferences.hydrationGlassML) ml")
                            .scaledNumericFont(size: 20, weight: .semibold)
                            .foregroundStyle(FouleeColor.water)
                    }
                    .accessibilityLabel("Taille d'un verre")
                    .accessibilityValue("\(preferences.hydrationGlassML) ml")
                    .sensoryFeedback(.selection, trigger: preferences.hydrationGlassML)
                }
                Divider()
                HydrationReminderSettings(preferences: preferences)
            }
        }
    }

    /// `nil` greys the stepper's button at the end of the range.
    private func glassStep(increasing: Bool) -> (() -> Void)? {
        HydrationMath.glassSize(after: preferences.hydrationGlassML, increasing: increasing).map { size in
            { preferences.hydrationGlassML = size }
        }
    }
}
