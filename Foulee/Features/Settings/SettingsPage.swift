import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The pages the Réglages home drills into (issue #393), one per theme. Each
/// carries the glyph and tint its home row draws. Seven rows: the wrist has
/// its own page, and the theme, what a share shows and what the Lock Screen
/// shows are one page, Affichage.
enum SettingsPage: Hashable {
    case goals
    case hydration
    /// Ta montre (#1315): the Apple Watch's settings and the Garmin guide.
    case watch
    /// The sensors of an outing without a watch (#1222, #1223), from Ta montre.
    case sensors
    /// The routines for the wrist (#883), from Ta montre.
    case routines
    /// The gyms and their empty weights (#983), from Ta montre.
    case gyms
    case notifications
    case access
    /// Affichage: the theme, the shared route and the Lock Screen.
    case display
    case about

    var title: LocalizedStringResource {
        switch self {
        case .goals: "Objectifs"
        case .hydration: "Hydratation"
        case .watch: "Ta montre"
        case .sensors: "Capteurs"
        case .routines: "Routines"
        case .gyms: "Salles"
        case .notifications: "Notifications"
        case .access: "Autorisations"
        case .display: "Affichage"
        case .about: "À propos"
        }
    }

    var icon: String {
        switch self {
        case .goals: FouleeIcon.target
        case .hydration: FouleeIcon.water
        case .watch: FouleeIcon.watch
        case .sensors: FouleeIcon.sensor
        case .routines: SessionActivity.strength.icon
        case .gyms: FouleeIcon.gym
        case .notifications: FouleeIcon.bell
        case .access: FouleeIcon.privacy
        case .display: FouleeIcon.appearance
        case .about: FouleeIcon.info
        }
    }

    var tint: Color {
        switch self {
        case .goals: FouleeColor.success
        case .hydration: FouleeColor.water
        case .watch, .sensors: FouleeColor.accentEnd
        case .routines, .gyms: ActivityPalette.training
        case .notifications: FouleeColor.danger
        case .access: FouleeColor.warning
        case .display: FouleeColor.accentSecondary
        case .about: .gray
        }
    }
}

/// The page behind a `SettingsPage`, pushed on the Réglages stack.
struct SettingsPageView: View {
    let page: SettingsPage
    @Bindable var preferences: UserPreferences
    let access: AccessStore
    let routines: RoutineStore
    let gyms: GymStore
    let watch: WatchAvailability
    /// Closes Réglages: from the « × » of a pushed page, so leaving never
    /// takes « Retour » first, and once Foulée is reset, for the onboarding
    /// to show.
    let onClose: () -> Void

    var body: some View {
        if page == .routines {
            // A list, to reorder and delete in place.
            RoutinesScreen(store: routines).toolbar { closeButton }
        } else if page == .gyms {
            GymsScreen(store: gyms).toolbar { closeButton }
        } else {
            pageBody.toolbar { closeButton }
        }
    }

    private var closeButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Fermer", systemImage: FouleeIcon.close, action: onClose)
        }
    }

    private var pageBody: some View {
        ScrollView {
            FouleeGlassGroup {
                VStack(spacing: 16) {
                    content
                }
                .screenColumn()
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
        }
        // No background: the stack sits on the sheet's `Wallpaper`,
        // as the Bilan's pushed detail does.
        .navigationTitle(page.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .goals: SettingsGoalsPage(preferences: preferences)
        case .hydration: GlassSection { HydrationSettingsContent(preferences: preferences) }
        case .routines, .gyms: EmptyView()
        case .notifications: SettingsNotificationsPage(preferences: preferences, store: access)
        case .watch: SettingsWatchPage(preferences: preferences, watch: watch, routines: routines, gyms: gyms)
        case .sensors: SettingsSensorsPage()
        case .access: SettingsAccessPage(store: access)
        case .display: SettingsDisplayPage(preferences: preferences)
        case .about: SettingsAboutPage(preferences: preferences, onReset: onClose)
        }
    }
}
