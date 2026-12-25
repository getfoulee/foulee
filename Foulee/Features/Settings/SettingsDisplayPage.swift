import FouleeDesignSystem
import SwiftUI

/// Affichage: how Foulée looks, and what it shows to others. The theme,
/// applied to every screen and sheet, the Home Screen icon, then the route on
/// a shared picture and the figures on the Lock Screen.
struct SettingsDisplayPage: View {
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
        GlassSection("Icône", footer: "L'icône de Foulée sur ton écran d'accueil. Ta montre garde la première.") {
            AppIconPicker()
        }
        GlassSection(
            "Parcours partagé",
            footer: """
            Ce que montre l'image d'une séance que tu partages. « Départ et arrivée masqués » retire \
            les 200 premiers et derniers mètres, du parcours comme de la carte.
            """
        ) {
            Picker("Parcours partagé", selection: $preferences.sharedRouteDisplay) {
                ForEach(SharedRouteDisplay.allCases) { display in
                    Text(display.label).tag(display)
                }
            }
            // A menu, as a challenge's sport: three labels this long do not
            // fit three segments.
            .pickerStyle(.menu)
            .tint(FouleeColor.accentText)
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
