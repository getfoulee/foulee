import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Notifications (issue #394): every reminder the app can send, in one place,
/// under what iOS actually allows — a toggle left on while iOS blocks Foulée
/// would otherwise promise a reminder that never comes.
struct SettingsNotificationsPage: View {
    @Bindable var preferences: UserPreferences
    /// Owned by `SettingsScreen`, so its home row reflects a grant made here.
    let store: NotificationPermissionStore

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 16) {
            permissionBanner
            GlassSection {
                outingReminderToggle
                Divider()
                SettingsToggle(
                    "Bilan de la semaine et du mois",
                    detail: "Le dimanche à 19 h, et le 1er du mois à 9 h.",
                    isOn: $preferences.recapNotificationsEnabled
                )
                Divider()
                SettingsToggle(
                    "Après une séance",
                    detail: "Quand une séance arrive de ta montre : rythme, records, régularité.",
                    isOn: $preferences.sessionNotificationsEnabled
                )
                if preferences.hydrationEnabled {
                    Divider()
                    hydrationReminder
                }
            }
        }
    }

    /// Before the time slot, or in the evening without one (#932) — then
    /// with its hour right under the switch (#1315).
    @ViewBuilder
    private var outingReminderToggle: some View {
        if preferences.timeSlotEnabled {
            SettingsToggle(
                "Rappel avant ta séance",
                detail: "10 minutes avant ton créneau, sur les jours actifs.",
                isOn: $preferences.notificationsEnabled
            )
        } else {
            SettingsToggle(
                "Rappel du soir",
                detail: "Si ton objectif du jour n'est pas atteint.",
                isOn: $preferences.notificationsEnabled
            )
            if preferences.notificationsEnabled {
                DatePicker(
                    "Heure du rappel",
                    selection: Binding(
                        get: { preferences.eveningReminderTime.dateToday() },
                        set: { preferences.eveningReminderTime = TimeOfDay(date: $0) }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .font(FouleeFont.body)
                .datePickerStyle(.compact)
            }
        }
    }

    @ViewBuilder
    private var permissionBanner: some View {
        switch store.permission {
        case .denied:
            SettingsBanner(
                message: "Les notifications de Foulée sont coupées dans iOS : aucun rappel ne peut arriver.",
                icon: FouleeIcon.notificationsOff,
                action: "Ouvrir les réglages"
            ) {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
        case .notDetermined:
            SettingsBanner(
                message: "Foulée n'a pas encore la permission de t'envoyer des rappels.",
                icon: FouleeIcon.notificationsOff,
                action: "Autoriser"
            ) {
                Task { await store.request() }
            }
        case .unknown, .allowed:
            EmptyView()
        }
    }

    /// The water reminders' one switch is in the Hydratation page, with their
    /// window and rhythm (#1308): here, where they stand and the way there —
    /// two switches for one setting read as two settings.
    private var hydrationReminder: some View {
        NavigationLink(value: SettingsPage.hydration) {
            SettingsRow(
                icon: FouleeIcon.water,
                tint: FouleeColor.water,
                title: "Rappels d'eau",
                summary: preferences.hydrationRemindersEnabled
                    ? SettingsSummary.hydrationReminders(
                        start: preferences.hydrationWindowStart,
                        end: preferences.hydrationWindowEnd,
                        intervalMinutes: preferences.hydrationIntervalMinutes
                    )
                    : String(localized: "Aucun rappel")
            )
        }
        .buttonStyle(.pressable)
        .accessibilityHint("Les régler dans Hydratation")
    }
}
