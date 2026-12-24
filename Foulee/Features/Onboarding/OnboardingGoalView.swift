import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Third onboarding screen — « Ton objectif »: the active days and the
/// minutes a day (#924). All edits land in `UserPreferences` immediately (no
/// save button).
///
/// No time slot: a new install has none (`timeSlotEnabled`, #929), and one
/// is chosen later in Réglages by whoever wants it. The walking window this
/// screen used to ask for keeps its keys, so an install that set one keeps it.
struct OnboardingGoalView: View {
    @Bindable var preferences: UserPreferences
    var onContinue: () -> Void

    var body: some View {
        OnboardingScaffold(
            step: .goal,
            title: "Ton objectif",
            subtitle: "Les jours où tu veux bouger, et combien de minutes."
        ) {
            daysSection
            goalSection
        } footer: {
            // Held back until a day is ticked (#1314): a goal with no day has
            // nothing to follow, and the screen says why above.
            PrimaryButton(title: "Continuer", systemIcon: nil, action: onContinue)
                .disabled(preferences.activeDays.isEmpty)
        }
    }

    private var daysSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Jours")
            HStack(spacing: 8) {
                ForEach(Weekday.allCases) { day in
                    DayChip(
                        day: day,
                        active: preferences.activeDays.contains(day),
                        toggle: { toggle(day: day) }
                    )
                }
            }
            if preferences.activeDays.isEmpty {
                Text("Choisis au moins un jour.")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
        }
    }

    private func toggle(day: Weekday) {
        preferences.activeDays = preferences.activeDays.toggling(day)
    }

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Objectif quotidien")
            VStack(spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(preferences.minutesGoal)")
                        .scaledNumericFont(size: 44)
                    Text("minutes")
                        .font(FouleeFont.lead)
                        .foregroundStyle(FouleeColor.secondaryText)
                }
                // The slider below says it, as its value.
                .accessibilityHidden(true)
                Slider(
                    value: Binding(
                        get: { Double(preferences.minutesGoal) },
                        set: { preferences.minutesGoal = Int($0) }
                    ),
                    in: 10...60,
                    step: 5
                ) {
                    Text("Objectif quotidien")
                }
                // The minutes' colour, as on the home's track.
                .tint(FouleeColor.minutes)
                .accessibilityValue("\(preferences.minutesGoal) minutes")
                HStack {
                    Text("10 min").font(FouleeFont.caption).foregroundStyle(FouleeColor.secondaryText)
                    Spacer()
                    Text("60 min").font(FouleeFont.caption).foregroundStyle(FouleeColor.secondaryText)
                }
                .accessibilityHidden(true)
            }
            .padding(18)
            .fouleeGlass(cornerRadius: FouleeRadius.inner)
        }
    }

    private func sectionLabel(_ title: LocalizedStringResource) -> some View {
        Text(title)
            .sectionEyebrow()
    }
}
