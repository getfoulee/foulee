import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Planning: the days the streak follows, and the optional time slot the
/// outing reminder precedes.
struct SettingsSchedulePage: View {
    @Bindable var preferences: UserPreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GlassSection("Jours actifs", footer: "Un jour non coché ne casse jamais ta série.") {
            HStack(spacing: 8) {
                ForEach(Weekday.allCases) { day in
                    DayChip(
                        day: day,
                        active: preferences.activeDays.contains(day),
                        toggle: { toggle(day: day) }
                    )
                }
            }
            .frame(maxWidth: .infinity)
        }
        // Optional since #930: many people move whenever they like. The hours
        // stay stored while the slot is off, so turning it back on finds them.
        GlassSection("Plage horaire", footer: footer) {
            SettingsToggle(
                "Plage horaire",
                detail: "Ta série compte toutes tes séances, à toute heure.",
                isOn: $preferences.timeSlotEnabled.animation(reduceMotion ? nil : .default)
            )
            if preferences.timeSlotEnabled {
                TimeWindowPicker(start: $preferences.walkWindowStart, end: $preferences.walkWindowEnd)
            } else {
                eveningReminderPicker
            }
        }
    }

    private var footer: LocalizedStringResource {
        preferences.timeSlotEnabled
            ? "Le rappel de sortie arrive 10 minutes avant son début."
            : "Le rappel du soir n'arrive que si ton objectif du jour n'est pas atteint."
    }

    /// Without a slot, the hour of the evening reminder (#932).
    private var eveningReminderPicker: some View {
        DatePicker(
            "Rappel du soir",
            selection: Binding(
                get: { preferences.eveningReminderTime.dateToday() },
                set: { preferences.eveningReminderTime = TimeOfDay(date: $0) }
            ),
            displayedComponents: .hourAndMinute
        )
        .font(FouleeFont.headline)
        .datePickerStyle(.compact)
    }

    private func toggle(day: Weekday) {
        if preferences.activeDays.contains(day) {
            preferences.activeDays.remove(day)
        } else {
            preferences.activeDays.insert(day)
        }
    }
}
