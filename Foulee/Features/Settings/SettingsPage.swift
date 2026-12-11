import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The pages the Réglages home drills into (issue #393), one per theme. Each
/// carries the glyph and tint its home row draws.
enum SettingsPage: Hashable {
    case goals
    case schedule
    case hydration
    /// The routines for the wrist (#883).
    case routines
    /// The gyms and their empty weights (#983).
    case gyms
    case notifications
    case access
    case appearance
    case about

    var title: LocalizedStringResource {
        switch self {
        case .goals: "Objectifs"
        case .schedule: "Planning"
        case .hydration: "Hydratation"
        case .routines: "Routines"
        case .gyms: "Salles"
        case .notifications: "Notifications"
        case .access: "Autorisations"
        case .appearance: "Apparence"
        case .about: "À propos"
        }
    }

    var icon: String {
        switch self {
        case .goals: FouleeIcon.target
        case .schedule: "calendar"
        case .hydration: "drop.fill"
        case .routines: SessionActivity.strength.icon
        case .gyms: FouleeIcon.gym
        case .notifications: FouleeIcon.bell
        case .access: "hand.raised.fill"
        case .appearance: "circle.lefthalf.filled"
        case .about: "info.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .goals: FouleeColor.success
        case .schedule: FouleeColor.accentSecondary
        case .hydration: FouleeColor.water
        case .routines, .gyms: ActivityPalette.training
        case .notifications: FouleeColor.danger
        case .access: FouleeColor.warning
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
        case .schedule: SettingsSchedulePage(preferences: preferences)
        case .hydration: GlassSection { HydrationSettingsContent(preferences: preferences) }
        case .routines, .gyms: EmptyView()
        case .notifications: SettingsNotificationsPage(preferences: preferences, store: permission)
        case .access: SettingsAccessPage(store: access)
        case .appearance: SettingsAppearancePage(preferences: preferences)
        case .about: SettingsAboutPage(preferences: preferences)
        }
    }
}
