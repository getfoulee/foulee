import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Notifications (issue #394): every reminder the app can send, in one place,
/// under what iOS actually allows — a toggle left on while iOS blocks Foulée
/// would otherwise promise a reminder that never comes.
struct SettingsNotificationsPage: View {
    @Bindable var preferences: UserPreferences
    /// Owned by `SettingsScreen`, so its home rows reflect a grant made here.
    let store: AccessStore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 16) {
            permissionBanner
            outingReminder
            GlassSection {
                SettingsToggle(
                    "Bilan de la semaine et du mois",
                    detail: "Le dimanche à 19 h, et le 1er du mois à 9 h.",
                    isOn: $preferences.recapNotificationsEnabled
                )
                Divider()
                // Any session this iPhone did not record: a watch's, Garmin's,
                // another app's (`SessionNotifier`), so shown without a watch.
                SettingsToggle(
                    "Après une séance",
                    detail: "Quand une séance arrive d'une montre ou d'une autre app : rythme, records, régularité.",
                    isOn: $preferences.sessionNotificationsEnabled
                )
                if preferences.hydrationEnabled {
                    Divider()
                    hydrationReminder
                }
            }
        }
    }

    /// The session's reminder and the one choice of when it comes: in the
    /// evening, at its hour (#932), or before the time slot, with its hours.
    /// With the reminder off, the time slot keeps a switch of its own: it
    /// also sets the home's countdown and weather (ADR 0025 D3). The hours
    /// stay stored while the slot is off, so choosing it again finds them.
    private var outingReminder: some View {
        GlassSection(
            footer: preferences.timeSlotEnabled && preferences.notificationsEnabled
                ? "Ton créneau règle aussi le compte à rebours et la météo de l'accueil."
                : nil
        ) {
            SettingsToggle(
                "Rappel de séance",
                detail: preferences.timeSlotEnabled
                    ? "10 minutes avant ton créneau, sur les jours actifs."
                    : "Le soir d'un jour actif, si ton objectif du jour n'est pas atteint.",
                isOn: $preferences.notificationsEnabled
            )
            TimeSlotChoice(
                isReminderOn: preferences.notificationsEnabled,
                isOn: $preferences.timeSlotEnabled.animation(reduceMotion ? nil : .default)
            )
            if preferences.timeSlotEnabled {
                TimeWindowPicker(start: $preferences.walkWindowStart, end: $preferences.walkWindowEnd)
            } else if preferences.notificationsEnabled {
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
        switch store.notifications {
        case .denied: NotificationsDeniedBanner()
        case .notDetermined: UnaskedPermissionBanner(permission: .notifications, store: store)
        case .unknown, .allowed: EmptyView()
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

/// Whether the day has a time slot: when the reminder comes while there is
/// one, a switch that says what else the slot does while there is none.
/// « Moment du rappel » over reminders switched off hid the way to the home's
/// countdown.
struct TimeSlotChoice: View {
    let isReminderOn: Bool
    @Binding var isOn: Bool

    var body: some View {
        if isReminderOn {
            Picker("Moment du rappel", selection: $isOn) {
                Text("Le soir").tag(false)
                Text("Avant ton créneau").tag(true)
            }
            .pickerStyle(.segmented)
        } else {
            Divider()
            SettingsToggle(
                "Ton créneau",
                detail: "Le compte à rebours et la météo de l'accueil suivent ces heures.",
                isOn: $isOn
            )
        }
    }
}
