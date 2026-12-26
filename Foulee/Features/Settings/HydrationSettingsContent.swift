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
                    // In litres by 200 ml, or in fluid ounces by 8: stored
                    // in millilitres either way.
                    SettingsSlider(
                        title: "Objectif quotidien",
                        value: Binding(
                            get: { goalScale.entered(millilitres: preferences.hydrationGoalML) },
                            set: { preferences.hydrationGoalML = goalScale.millilitres(entered: $0) }
                        ),
                        range: goalScale.range,
                        step: goalScale.step,
                        tint: FouleeColor.water
                    ) { volumeText(millilitres: goalScale.millilitres(entered: $0)) }
                }
                SettingsField("Taille d'un verre", footer: "Chaque « J'ai bu » ajoute un verre.") {
                    // Eleven sizes rather than a slider's 46 notches.
                    Stepper(
                        onIncrement: glassStep(increasing: true),
                        onDecrement: glassStep(increasing: false)
                    ) {
                        Text(verbatim: servingText(millilitres: preferences.hydrationGlassML))
                            .scaledNumericFont(size: 20, weight: .semibold)
                            .foregroundStyle(FouleeColor.water)
                    }
                    .accessibilityLabel("Taille d'un verre")
                    .accessibilityValue(Text(verbatim: spokenMillilitresText(preferences.hydrationGlassML)))
                    .sensoryFeedback(.selection, trigger: preferences.hydrationGlassML)
                }
                Divider()
                HydrationReminderSettings(preferences: preferences)
            }
        }
    }

    private var goalScale: HydrationMath.GoalScale { HydrationMath.goalScale() }

    /// `nil` greys the stepper's button at the end of the range.
    private func glassStep(increasing: Bool) -> (() -> Void)? {
        HydrationMath.glassSize(after: preferences.hydrationGlassML, increasing: increasing).map { size in
            { preferences.hydrationGlassML = size }
        }
    }
}
