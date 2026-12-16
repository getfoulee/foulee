import SwiftUI

/// Apparence: the theme, applied to every screen and sheet.
struct SettingsAppearancePage: View {
    @Bindable var preferences: UserPreferences

    var body: some View {
        GlassSection("Thème", footer: "« Système » suit le réglage clair ou sombre de ton iPhone.") {
            Picker("Thème", selection: $preferences.themeMode) {
                ForEach(ThemeMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
        }
        GlassSection(
            "Parcours partagé",
            footer: """
            Ce que montre l'image d'une séance que tu partages. « Départ et arrivée masqués » retire \
            les 200 premiers et derniers mètres, du tracé comme de la carte.
            """
        ) {
            Picker("Parcours partagé", selection: $preferences.sharedRouteDisplay) {
                ForEach(SharedRouteDisplay.allCases) { display in
                    Text(display.label).tag(display)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        }
        // #717: the switch the widgets and the Live Activity read.
        GlassSection("Écran verrouillé") {
            SettingsToggle(
                "Masquer les chiffres",
                detail: "Tant que ton iPhone est verrouillé, les widgets et ta séance en cours cachent tes chiffres.",
                isOn: $preferences.hidesFiguresWhenLocked
            )
        }
    }
}
