import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Objectifs: the days the streak follows, how much a day, the optional time
/// slot, and the sports « Autre sport » lists first. The Planning page joined
/// it in #1315, as the onboarding asks for them together.
struct SettingsGoalsPage: View {
    @Bindable var preferences: UserPreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GlassSection("Jours actifs", footer: "Au moins un jour. Un jour non coché ne casse jamais tes jours d'affilée.") {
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
        // The session duration that drives the ring and the « démarrer ta
        // sortie » flow.
        GlassSection("Objectif d'activité") {
            SettingsSlider(
                title: "Objectif d'activité",
                value: $preferences.minutesGoal,
                range: 10...60,
                step: 5,
                tint: FouleeColor.accentMid
            ) { "\($0) min" }
        }
        // Tracked all day — a session only contributes to it — so it stands
        // apart from the activity goal.
        GlassSection("Objectif de pas", footer: "Compté toute la journée, tes séances incluses.") {
            SettingsSlider(
                title: "Objectif de pas",
                value: $preferences.stepsGoal,
                range: 2_000...15_000,
                step: 500,
                tint: FouleeColor.accentMid
            ) { String(localized: "\($0.groupedText()) pas") }
        }
        // Optional since #930: many people move whenever they like. The hours
        // stay stored while the slot is off, so turning it back on finds them.
        // The evening reminder's hour sits by its switch, in Notifications.
        GlassSection(
            "Créneau",
            footer: preferences.timeSlotEnabled ? "Le rappel de séance arrive 10 minutes avant ton créneau." : nil
        ) {
            SettingsToggle(
                "Créneau",
                detail: "Tes jours d'affilée comptent toutes tes séances, à toute heure.",
                isOn: $preferences.timeSlotEnabled.animation(reduceMotion ? nil : .default)
            )
            if preferences.timeSlotEnabled {
                TimeWindowPicker(start: $preferences.walkWindowStart, end: $preferences.walkWindowEnd)
            }
        }
        favoriteSports
    }

    /// One row per sport, ticked when favourite (#835), in place of the
    /// walk / run / both control that could name no third sport. Glass rows
    /// of their own, so not inside a glass section. The footnote is the
    /// literal truth rather than reassurance: the streak, the record and the
    /// calendar count exercise minutes across every activity type and never
    /// read this preference (#220).
    private var favoriteSports: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Sports favoris")
                .font(FouleeFont.headline)
                .accessibilityAddTraits(.isHeader)
            FavoriteSportsList(favorites: preferences.favoriteSports) { sport in
                preferences.favoriteSports = SportChoice.toggling(sport, in: preferences.favoriteSports)
            }
            Text("En tête de « Autre sport ». Tes jours d'affilée comptent toutes tes activités, quel que soit ce choix.")
                .font(FouleeFont.footnote)
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The last day stays ticked (#1314): no « Continuer » here to hold back.
    private func toggle(day: Weekday) {
        preferences.activeDays = preferences.activeDays.toggling(day, keepingOne: true)
    }
}
