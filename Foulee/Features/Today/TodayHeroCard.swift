import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The big top card of the Today screen. Switches between
/// "sortie à venir" and "sortie terminée" presentations driven by
/// `snapshot.hasWalkedToday`. The bell next to the primary CTA opens
/// a menu to snooze the reminder or flip the global notifications
/// toggle without leaving the screen.
///
/// The copy is activity-neutral on purpose (#222): the card is read every
/// day, and naming one activity is what made a runner feel the app wasn't
/// for them. Only the ring glyph follows `activityMode` — it can say
/// "course" in one symbol without a sentence having to commit to it.
/// "Sortie" is the app's single user-facing noun for the thing you go and
/// do; "séance" is kept for the HealthKit record it produces.
struct TodayHeroCard: View {
    /// Read from the environment rather than passed in: `RootView` injects it
    /// app-wide, and the alternative was threading a purely cosmetic value
    /// through `TodayScreen` and `TodaySnapshot`.
    @Environment(UserPreferences.self) private var preferences

    var snapshot: TodaySnapshot
    /// The wrist an outing is already running on (issue #279). The card offers
    /// to *watch* it rather than to start a second one — the watch is the only
    /// device HealthKit lets mirror, so a phone session beside it would be
    /// invisible from there and would leave two overlapping records in Santé.
    var mirroring: MirroredDevice?
    /// A watch app is installed, so the outing can be measured at the wrist
    /// instead (issue #283).
    var canStartOnWatch = false
    var onStartOnWatch: () -> Void = {}
    /// Where a start asked of the watch stands (#911).
    var watchStart = WatchStart.idle
    /// What « Démarrer » starts: the last sport (#743).
    var sport: SessionActivity = .walking
    /// « Autre sport »: the picker, favourites first.
    var onChooseSport: () -> Void = {}
    var notificationsEnabled: Bool
    /// System permission is denied: the pref alone would lie ("activés" while
    /// iOS delivers nothing), so the bell surfaces the real state instead.
    var notificationsDenied: Bool
    var onStart: () -> Void
    var onSummary: () -> Void
    /// The forecast on the card opens its detail.
    var onWeatherTap: () -> Void = {}
    var onSnooze: (TimeInterval) -> Void
    var onToggleNotifications: () -> Void
    var onOpenNotificationSettings: () -> Void

    /// Bumped each time a ring closes while the card is on screen (#368): it
    /// replays the burst and the haptic, both keyed on it.
    @State private var celebrations = 0
    /// Reminders put off, for their haptic (#919).
    @State private var snoozes = 0

    /// Step-goal fill (outer ring), clamped so overshoot doesn't wrap.
    private var stepsProgress: Double {
        guard snapshot.stepsGoal > 0 else { return 0 }
        return min(max(Double(snapshot.steps) / Double(snapshot.stepsGoal), 0), 1)
    }

    /// Activity-goal fill (inner ring). Full once the session is marked done so
    /// the ring closes even if the logged minutes round just under the goal.
    private var minutesProgress: Double {
        if snapshot.hasWalkedToday { return 1 }
        guard snapshot.minutesGoal > 0 else { return 0 }
        return min(max(Double(snapshot.minutes) / Double(snapshot.minutesGoal), 0), 1)
    }

    var body: some View {
        // No step / minute pills under the ring: the stats grid below says the
        // same two numbers with their goals, and saying them twice on one
        // screen only made it busier. The ring's VoiceOver value still reads
        // both, so nothing is lost to anyone who cannot see the grid.
        VStack(spacing: 20) {
            // The ring above the text at the accessibility sizes: beside it,
            // the text column was so narrow that « Sortie terminée » broke
            // into syllables.
            AdaptiveStack(stacked: VStackLayout(alignment: .leading, spacing: 18), regular: HStackLayout(spacing: 18)) {
                ring
                content
            }
            actionRow
            if mirroring == nil {
                OtherSportButton(action: onChooseSport)
            }
        }
        // 22, not more: on an iPhone SE every extra point of margin comes out
        // of « Sortie terminée » and « Voir le bilan », which then truncate
        // and wrap.
        .padding(22)
        .fouleeGlass(cornerRadius: 28)
        .sensoryFeedback(.success, trigger: celebrations)
        .sensoryFeedback(FouleeHaptic.success, trigger: snoozes)
        // Only a change counts: a goal already met when the home opens was
        // celebrated when it happened, not again on every launch.
        .onChange(of: DailyGoals(snapshot)) { old, new in
            if new.closesARing(since: old) { celebrations += 1 }
        }
    }

    private var ring: some View {
        DualProgressRing(outerProgress: stepsProgress, innerProgress: minutesProgress) {
            ringCenter
        }
        .frame(width: 128, height: 128)
        .overlay {
            if celebrations > 0 {
                CelebrationBurst(radius: 100)
                    .id(celebrations)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progression du jour")
        .accessibilityValue(ringAccessibilityValue)
    }

    private var ringAccessibilityValue: Text {
        let steps = snapshot.steps.groupedText()
        let stepsGoal = snapshot.stepsGoal.groupedText()
        return Text("Pas \(steps) sur \(stepsGoal), activité \(snapshot.minutes) sur \(snapshot.minutesGoal) minutes")
    }

    @ViewBuilder
    private var ringCenter: some View {
        if snapshot.hasWalkedToday {
            VStack(spacing: 2) {
                Image(systemName: FouleeIcon.check)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(FouleeColor.accentMid)
                Text("Fait")
                    .font(FouleeFont.footnote.weight(.semibold))
            }
        } else {
            Image(systemName: preferences.activityMode.icon)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(FouleeColor.accentMid)
        }
    }

    @ViewBuilder
    private var content: some View {
        if snapshot.hasWalkedToday {
            VStack(alignment: .leading, spacing: 10) {
                Chip(
                    label: "Sortie terminée",
                    systemIcon: FouleeIcon.check,
                    tint: ReadablePalette.greenText,
                    fill: FouleeColor.success.opacity(0.16)
                )
                Text("Bravo, \(Text(durationText(minutes: snapshot.minutes)).foregroundStyle(MetricID.minutes.tint)) d'activité")
                    .font(FouleeFont.title3)
                    .accessibilityLabel("Bravo, \(spokenDurationText(minutes: snapshot.minutes)) d'activité")
                // The weather stays once the outing is done, in one line —
                // where « Streak prolongée à N jours » used to be, which the
                // flame in the header now says.
                if snapshot.weather.isAvailable {
                    weatherButton
                }
            }
        } else if snapshot.isRestDay {
            VStack(alignment: .leading, spacing: 10) {
                Chip(
                    label: "Jour de repos",
                    systemIcon: "moon.stars.fill",
                    tint: ReadablePalette.indigoText,
                    fill: FouleeColor.accentSecondary.opacity(0.16)
                )
                Text(snapshot.movedOnRestDay
                    ? "Pas de sortie prévue, et tu bouges quand même : bravo."
                    : "Pas de sortie prévue aujourd'hui — profite de ta pause.")
                    .font(FouleeFont.title3)
                if snapshot.weather.isAvailable {
                    weatherButton
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Chip(
                    label: countdownLabel,
                    systemIcon: snapshot.walkWindowStart == nil ? FouleeIcon.target : FouleeIcon.timer,
                    tint: ReadablePalette.purpleText,
                    fill: FouleeColor.accentMid.opacity(0.16)
                )
                // Same shape as « Bravo » once done: what the day is at, then
                // the weather on one line.
                minutesToGoText
                    .font(FouleeFont.title3)
                windowDetail
            }
        }
    }

    /// The forecast on one line, opening its detail — the same in every state
    /// of the card.
    private var weatherButton: some View {
        // A `Button` already reads as one element; `.accessibilityElement`
        // here would make it stop reading as a button.
        //
        // 44 pt tall to the finger (issue #658), without moving the card: the
        // line is a footnote, 16 pt high, and the padding inside the button
        // is taken back outside it.
        Button(action: onWeatherTap) {
            weatherLine
                .padding(.vertical, 14)
                .contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .padding(.vertical, -14)
        .accessibilityLabel(weatherLabel)
        .accessibilityValue(
            "\(snapshot.weather.temperatureCelsius) degrés, \(snapshot.weather.condition), \(snapshot.weather.advice)"
        )
        .accessibilityHint("Voir le détail météo")
        // Same handle the old weather card carried: the App Store capture
        // (issue #235) taps it to open the sheet.
        .accessibilityIdentifier(TodayAccessibility.weatherCard)
    }

    /// « Météo à 12:00 » for the slot's forecast, « Météo actuelle » without
    /// a slot (#931).
    private var weatherLabel: LocalizedStringResource {
        guard let start = snapshot.walkWindowStart else { return "Météo actuelle" }
        return "Météo à \(start.clockText)"
    }

    private var weatherLine: some View {
        HStack(spacing: 6) {
            Image(systemName: FouleeIcon.sun)
                .foregroundStyle(FouleeColor.warning)
            Text("\(snapshot.weather.temperatureCelsius)° · \(snapshot.weather.condition)")
                .foregroundStyle(.secondary)
        }
        .font(FouleeFont.footnote)
    }

    private var actionRow: some View {
        // Two side-by-side pills can't fit their labels once text reaches
        // the accessibility sizes — stack them instead.
        AdaptiveStack(stacked: VStackLayout(spacing: 10), regular: HStackLayout(spacing: 10)) {
            if let mirroring {
                PrimaryButton(title: "Séance en cours sur \(mirroring.name)", systemIcon: mirroring.icon, action: onStart)
            } else if canStartOnWatch {
                // The wrist first, because it records a *better* outing: real
                // HealthKit samples, heart rate, and the leg-by-leg split of
                // issue #265, none of which the phone can produce.
                //
                // The phone's own start stays, as the secondary. Demoting it
                // outright would be a behaviour change nobody has been able to
                // try — nothing about this path is exercisable off a wrist.
                StartOnWatchButton(sport: sport, state: watchStart, action: onStartOnWatch)
                SecondaryButton(title: "Sur l'iPhone", systemIcon: FouleeIcon.play, action: onStart)
            } else if snapshot.hasWalkedToday {
                // Goal already met: still let the user start another session —
                // the single summary button used to be the only option.
                SecondaryButton(title: "Voir le bilan", systemIcon: FouleeIcon.sparkle, action: onSummary)
                PrimaryButton(title: "Repartir · \(sport.label)", systemIcon: sport.icon, action: onStart)
            } else {
                PrimaryButton(title: "Démarrer · \(sport.label)", systemIcon: sport.icon, action: onStart)
                reminderMenu
            }
        }
    }

    /// The pref says on, but iOS won't deliver anything.
    private var remindersBlocked: Bool { notificationsEnabled && notificationsDenied }

    private var reminderMenu: some View {
        Menu {
            Section("Plus tard") {
                Button {
                    snooze(30 * 60)
                } label: {
                    Label("Dans 30 minutes", systemImage: "clock")
                }
                Button {
                    snooze(60 * 60)
                } label: {
                    Label("Dans 1 heure", systemImage: "clock")
                }
            }
            if remindersBlocked {
                Button {
                    onOpenNotificationSettings()
                } label: {
                    Label("Autoriser dans Réglages", systemImage: "gear")
                }
            }
            Button(role: notificationsEnabled ? .destructive : nil) {
                onToggleNotifications()
            } label: {
                Label(
                    notificationsEnabled ? "Désactiver les rappels" : "Activer les rappels",
                    systemImage: notificationsEnabled ? "bell.slash" : "bell"
                )
            }
        } label: {
            Image(systemName: notificationsEnabled && !remindersBlocked ? "bell.fill" : "bell.slash.fill")
                .font(.system(size: 20))
                .foregroundStyle(bellStyle)
                .frame(width: 50, height: 50)
                .background(Color.gray.opacity(0.16), in: Circle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Rappels de sortie")
        .accessibilityValue(Text(bellAccessibilityValue))
        .accessibilityHint("Reporter le rappel ou activer les rappels")
    }

    private var bellStyle: some ShapeStyle {
        if remindersBlocked { return AnyShapeStyle(.orange) }
        return notificationsEnabled ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary)
    }

    private var bellAccessibilityValue: LocalizedStringResource {
        if remindersBlocked { return "refusées dans Réglages" }
        return notificationsEnabled ? "activés" : "désactivés"
    }
}

extension TodayHeroCard {
    /// Put off, and felt (#919).
    fileprivate func snooze(_ interval: TimeInterval) {
        snoozes += 1
        onSnooze(interval)
    }
}

// MARK: - What is left, and the window countdown

extension TodayHeroCard {
    /// What is left of the activity goal, and that the steps are already in
    /// when they are: the streak counts the minutes alone (#1083).
    private var minutesToGoText: some View {
        let left = Text(durationText(minutes: minutesToGo)).foregroundStyle(MetricID.minutes.tint)
        let spoken = spokenDurationText(minutes: minutesToGo)
        return Group {
            if snapshot.stepsMetMinutesLeft {
                Text("Pas atteints · encore \(left) pour la série")
                    .accessibilityLabel("Objectif de pas atteint, encore \(spoken) d'activité pour la série")
            } else {
                Text("Encore \(left) d'activité")
                    .accessibilityLabel("Encore \(spoken) d'activité")
            }
        }
    }

    /// Minutes between `Date.now` and `snapshot.walkWindowStart` (today).
    /// Negative when the window already opened today, `nil` without one.
    private var minutesUntilWindow: Int? {
        guard let start = snapshot.walkWindowStart else { return nil }
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: .now)
        components.hour = start.hour
        components.minute = start.minute
        guard let windowStart = calendar.date(from: components) else { return nil }
        return Int(windowStart.timeIntervalSinceNow / 60)
    }

    /// "Départ dans …" rather than the old "Marche dans …" / "Marche du midi":
    /// the chip counts down to the window, and the window is the same one
    /// whatever the user does inside it (#222).
    ///
    /// Without a time slot (#931) there is nothing to count down to: the chip
    /// names the day's goal, which the line below spells out.
    private var countdownLabel: LocalizedStringResource {
        guard let minutes = minutesUntilWindow else { return "Objectif du jour" }
        if minutes <= 0 { return "C'est l'heure de bouger" }
        return "Départ dans \(durationText(minutes: minutes))"
    }

    /// What is left of the day's activity goal — never below zero.
    private var minutesToGo: Int {
        max(snapshot.minutesGoal - snapshot.minutes, 0)
    }

    /// Under the countdown: the weather for the outing, on one line.
    ///
    /// It replaced « Ta fenêtre est ouverte », which only repeated the chip.
    /// The forecast is for the window's start (`WeatherClient.forecast`), so
    /// here it is the weather the user will go out in.
    ///
    /// Without a forecast (location refused, WeatherKit down), the opening
    /// time takes the line before the window; once it is open, the chip
    /// already says everything.
    @ViewBuilder
    private var windowDetail: some View {
        if snapshot.weather.isAvailable {
            weatherButton
        } else if let start = snapshot.walkWindowStart, let minutes = minutesUntilWindow, minutes > 0 {
            Text("Fenêtre à \(start.clockText)")
                .font(FouleeFont.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
