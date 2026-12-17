import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The pages the Réglages home drills into (issue #393), one per theme. Each
/// carries the glyph and tint its home row draws. Eight rows since #1315:
/// the schedule joined the goals, the wrist got its own page, and what a
/// share or the Lock Screen shows moved out of Apparence.
enum SettingsPage: Hashable {
    case goals
    case hydration
    /// Ta montre (#1315): the Apple Watch's settings and the Garmin guide.
    case watch
    /// The routines for the wrist (#883), from Ta montre.
    case routines
    /// The gyms and their empty weights (#983), from Ta montre.
    case gyms
    case notifications
    case access
    /// Confidentialité (#1315): the shared route and the Lock Screen.
    case privacy
    case appearance
    case about

    var title: LocalizedStringResource {
        switch self {
        case .goals: "Objectifs"
        case .hydration: "Hydratation"
        case .watch: "Ta montre"
        case .routines: "Routines"
        case .gyms: "Salles"
        case .notifications: "Notifications"
        case .access: "Autorisations"
        case .privacy: "Confidentialité"
        case .appearance: "Apparence"
        case .about: "À propos"
        }
    }

    var icon: String {
        switch self {
        case .goals: FouleeIcon.target
        case .hydration: FouleeIcon.water
        case .watch: FouleeIcon.watch
        case .routines: SessionActivity.strength.icon
        case .gyms: FouleeIcon.gym
        case .notifications: FouleeIcon.bell
        case .access: FouleeIcon.privacy
        case .privacy: FouleeIcon.lock
        case .appearance: FouleeIcon.appearance
        case .about: FouleeIcon.info
        }
    }

    var tint: Color {
        switch self {
        case .goals: FouleeColor.success
        case .hydration: FouleeColor.water
        case .watch: FouleeColor.accentEnd
        case .routines, .gyms: ActivityPalette.training
        case .notifications: FouleeColor.danger
        case .access: FouleeColor.warning
        case .privacy: FouleeColor.accentSecondary
        case .appearance: FouleeColor.accentMid
        case .about: .gray
        }
    }
}

/// The page behind a `SettingsPage`, pushed on the Réglages stack.
struct SettingsPageView: View {
    let page: SettingsPage
    @Bindable var preferences: UserPreferences
    let permission: NotificationPermissionStore
    let access: AccessStore
    let routines: RoutineStore
    let gyms: GymStore
    let hasWatch: Bool
    /// Closes Réglages once Foulée is reset, for the onboarding to show.
    let onReset: () -> Void

    var body: some View {
        if page == .routines {
            // A list, to reorder and delete in place.
            RoutinesScreen(store: routines)
        } else if page == .gyms {
            GymsScreen(store: gyms)
        } else {
            pageBody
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
        // No background: the stack sits on the sheet's `SheetBackground`,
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
        case .notifications: SettingsNotificationsPage(preferences: preferences, store: permission)
        case .watch: SettingsWatchPage(preferences: preferences, hasWatch: hasWatch, routines: routines, gyms: gyms)
        case .access: SettingsAccessPage(store: access)
        case .privacy: SettingsPrivacyPage(preferences: preferences)
        case .appearance: SettingsAppearancePage(preferences: preferences)
        case .about: SettingsAboutPage(preferences: preferences, onReset: onReset)
        }
    }
}
