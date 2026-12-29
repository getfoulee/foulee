import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Ta montre (#1315): what only a watch uses, in one place — the Apple
/// Watch's ride pause, spoken announcements, routines and gyms, greyed out
/// until Foulée is on a paired watch, with what is missing said under them,
/// then the sensors and the Garmin guide, which need no Apple Watch. A
/// challenge is scheduled from here too (#1316), not from the Bilan: only the
/// watch's Exercice app ever runs it.
struct SettingsWatchPage: View {
    @Bindable var preferences: UserPreferences
    let watch: WatchAvailability
    let routines: RoutineStore
    let gyms: GymStore

    @State private var isShowingGarminGuide = false
    /// « Programmer sur ta montre » is open (#756).
    @State private var isPlanningChallenge = false
    @State private var challenges = ChallengeStore()
    @Dependency(\.date) private var date
    /// A sheet presented from a sheet doesn't inherit the theme — resolve it
    /// here, same as `TodayScreen` does for its own modals.
    @Environment(\.colorScheme) private var systemColorScheme

    var body: some View {
        GlassSection("Apple Watch", footer: watch.missing) {
            // A ride's stops on the watch (#843).
            SettingsToggle(
                "Pause automatique à vélo",
                detail: "Ta sortie à vélo se met en pause à l'arrêt et repart avec toi, sur ta montre.",
                isOn: $preferences.pausesRidesAtStops
            )
            Divider()
            // Said aloud on the watch, off by default: each kilometre (#1051),
            // or each mile where the region counts in miles (#1672), the
            // pause, the resume and each interval step (#1143).
            SettingsToggle(
                "Annoncer les \(UnitSystem.current.distance.pluralName()) et les étapes",
                detail: """
                Dans tes écouteurs, ta montre dit ton temps à chaque \(UnitSystem.current.distance.singularName()), \
                la pause, la reprise et tes étapes d'intervalles.
                """,
                isOn: $preferences.announcesKilometres
            )
            // Only with a watch WorkoutKit can send it to (#1029).
            if challenges.isSupported {
                Divider()
                Button { isPlanningChallenge = true } label: {
                    SettingsRow(
                        icon: FouleeIcon.calendarAdd,
                        tint: FouleeColor.accentEnd,
                        title: "Programmer sur ta montre",
                        summary: String(localized: "Un défi qui t'attend dans l'app Exercice")
                    )
                }
                .buttonStyle(.pressable)
            }
            Divider()
            SettingsPageLink(page: .routines, summary: routines.routines.isEmpty
                ? String(localized: "Aucune routine")
                : String(localized: "\(routines.routines.count) routines pour ta montre"))
            Divider()
            SettingsPageLink(page: .gyms, summary: gyms.items.isEmpty
                ? String(localized: "Poids à vide des machines")
                : String(localized: "\(gyms.items.count) salles"))
        }
        .disabled(watch != .ready)
        // For an outing without a watch, so never greyed out.
        GlassSection("Sans montre") {
            SettingsPageLink(page: .sensors, summary: String(localized: "Ceinture cardio, capteur de foulée"))
        }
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
        .sheet(isPresented: $isPlanningChallenge) {
            ChallengeSheet(
                store: challenges,
                sports: StreakChallenge.sports(favorites: preferences.favoriteSports)
                    .filter { StreakChallenge(sport: $0, date: date.now).isSupportedByWorkoutKit }
            ) { isPlanningChallenge = false }
            .preferredColorScheme(preferences.themeMode.colorScheme ?? systemColorScheme)
        }
    }
}

/// What stands between Réglages and the Apple Watch's settings: nothing, no
/// paired watch, or a paired watch without Foulée on it.
enum WatchAvailability: Equatable {
    case noWatch
    case appMissing
    case ready

    /// `isWatchAppInstalled` alone cannot tell a missing watch from a
    /// missing app.
    init(isPaired: Bool, isAppInstalled: Bool) {
        self = if isAppInstalled { .ready } else if isPaired { .appMissing } else { .noWatch }
    }

    /// What to do to get the greyed settings, `nil` when nothing is missing.
    var missing: LocalizedStringResource? {
        switch self {
        case .noWatch: "Avec une Apple Watch jumelée à cet iPhone."
        case .appMissing: "Installe Foulée sur ta montre, depuis l'app Watch de ton iPhone."
        case .ready: nil
        }
    }
}
