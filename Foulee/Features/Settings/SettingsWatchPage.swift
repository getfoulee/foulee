import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Ta montre (#1315): what only a watch uses, in one place — the Apple
/// Watch's ride pause, spoken announcements, routines and gyms, greyed out
/// without one, then the Garmin guide, which needs no Apple Watch.
struct SettingsWatchPage: View {
    @Bindable var preferences: UserPreferences
    let hasWatch: Bool
    let routines: RoutineStore
    let gyms: GymStore

    @State private var isShowingGarminGuide = false
    /// A sheet presented from a sheet doesn't inherit the theme — resolve it
    /// here, same as `TodayScreen` does for its own modals.
    @Environment(\.colorScheme) private var systemColorScheme

    var body: some View {
        GlassSection("Apple Watch", footer: hasWatch ? nil : "Avec une Apple Watch.") {
            // A ride's stops on the watch (#843).
            SettingsToggle(
                "Pause automatique à vélo",
                detail: "Ta sortie à vélo se met en pause à l'arrêt et repart avec toi, sur ta montre.",
                isOn: $preferences.pausesRidesAtStops
            )
            Divider()
            // Said aloud on the watch, off by default: each kilometre (#1051),
            // the pause, the resume and each interval step (#1143).
            SettingsToggle(
                "Annoncer les kilomètres et les étapes",
                detail: "Dans tes écouteurs, ta montre dit ton temps au kilomètre, la pause, la reprise et tes étapes d'intervalles.",
                isOn: $preferences.announcesKilometres
            )
            Divider()
            SettingsPageLink(page: .routines, summary: routines.routines.isEmpty
                ? String(localized: "Aucune routine")
                : String(localized: "\(routines.routines.count) routines pour ta montre"))
            Divider()
            SettingsPageLink(page: .gyms, summary: gyms.items.isEmpty
                ? String(localized: "Poids à vide des machines")
                : String(localized: "\(gyms.items.count) salles"))
        }
        .disabled(!hasWatch)
        .onChange(of: preferences.pausesRidesAtStops) { PhoneWatchSync.shared.resendLocalSettings() }
        .onChange(of: preferences.announcesKilometres) { PhoneWatchSync.shared.resendLocalSettings() }
        // The Garmin guide again, for the (common) case where the watch
        // arrives long after the onboarding. A sheet straight away: a page
        // holding a single link would only add a tap.
        GlassSection {
            Button { isShowingGarminGuide = true } label: {
                SettingsRow(
                    icon: FouleeIcon.watch,
                    tint: FouleeColor.accentEnd,
                    title: "Montre Garmin",
                    summary: String(localized: "Relier la montre, synchro vers Santé")
                )
            }
            .buttonStyle(.pressable)
        }
        .sheet(isPresented: $isShowingGarminGuide) {
            GarminSetupSheet { isShowingGarminGuide = false }
                .preferredColorScheme(preferences.themeMode.colorScheme ?? systemColorScheme)
        }
    }
}
