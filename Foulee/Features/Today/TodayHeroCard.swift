import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The big top card of the Today screen. Switches between
/// "sortie à venir" and "objectif atteint" presentations driven by
/// `snapshot.hasWalkedToday`; once the goal is reached, `completion` says
/// whether a session was recorded (« Sortie terminée ») or not (#1305).
/// The bell next to the primary CTA opens a menu to snooze the reminder
/// or flip the global notifications toggle without leaving the screen.
///
/// The copy is activity-neutral on purpose (#222): the card is read every
/// day, and naming one activity is what made a runner feel the app wasn't
/// for them. Only the ring glyph names a sport, the last one done (#1027) —
/// it can say "course" in one symbol without a sentence having to commit to
/// it.
/// "Séance" names any session; "sortie" only one done outdoors
/// (`SportDescriptor.isOuting`, #1297).
struct TodayHeroCard: View {
    var snapshot: TodaySnapshot
    /// What the reached goal came with: a session recorded today or not.
    var completion = DayCompletion.pending
    /// The wrist an outing is already running on (issue #279). The card offers
    /// to *watch* it rather than to start a second one — the watch is the only
    /// device HealthKit lets mirror, so a phone session beside it would be
    /// invisible from there and would leave two overlapping records in Santé.
    var mirroring: MirroredDevice?
    /// A watch app is installed, so the outing can be measured at the wrist
    /// instead (issue #283).
    var canStartOnWatch = false
    /// A Garmin watch already known, by its name in Garmin Connect
    /// (« Forerunner »): « Sur ma Forerunner » says how to start there
    /// (#1207). `nil` without one.
    var garminName: String?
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
    /// « Sur ma Forerunner »'s sheet (#1207).
    @State private var isShowingGarminStart = false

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
        VStack(spacing: 20) {
            // The ring above the text at the accessibility sizes: beside it,
            // the text column was so narrow that « Sortie terminée » broke
            // into syllables.
            AdaptiveStack(stacked: VStackLayout(alignment: .leading, spacing: 18), regular: HStackLayout(spacing: 18)) {
                ring
                content
            }
            VStack(spacing: 6) {
                actionRow
                if !links.isEmpty {
                    HeroLinkRow(links: links)
                }
            }
        }
        // 22, not more: on an iPhone SE every extra point of margin comes out
        // of « Sortie terminée » and the links, which then truncate and wrap.
        .padding(22)
        .fouleeGlass(cornerRadius: FouleeRadius.hero)
        .sheet(isPresented: $isShowingGarminStart) {
            GarminStartSheet(watchName: garminName ?? "") { isShowingGarminStart = false }
        }
        .sensoryFeedback(.success, trigger: celebrations)
        .sensoryFeedback(FouleeHaptic.success, trigger: snoozes)
        // Only a change counts: a goal already met when the home opens was
        // celebrated when it happened, not again on every launch.
        .onChange(of: DailyGoals(snapshot)) { old, new in
            if new.closesARing(since: old) { celebrations += 1 }
        }
    }

    /// The ring and, under it, which ring is which (#1309): two unlabelled
    /// circles left a first look guessing.
    private var ring: some View {
        VStack(spacing: 10) {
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
            TodayRingLegend(steps: snapshot.steps, minutes: snapshot.minutes)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progression du jour")
        .accessibilityValue(ringAccessibilityValue)
    }

    @ViewBuilder
    private var content: some View {
        if snapshot.hasWalkedToday {
            VStack(alignment: .leading, spacing: 10) {
                Chip(
                    label: completionLabel,
                    systemIcon: completion == .goalReached ? FouleeIcon.target : FouleeIcon.check,
                    tint: ReadablePalette.greenText,
                    fill: FouleeColor.success.opacity(0.16)
                )
                Text("Bravo, \(Text(durationText(minutes: snapshot.minutes)).foregroundStyle(MetricID.minutes.labelTint)) d'activité")
                    .font(FouleeFont.title3)
                    // Text-sized, so the deeper green (#1337); on as many
                    // lines as it needs beside the ring, never cut.
                    .fixedSize(horizontal: false, vertical: true)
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
                    systemIcon: FouleeIcon.evening,
                    tint: ReadablePalette.indigoText,
                    fill: FouleeColor.accentSecondary.opacity(0.16)
                )
                Text(snapshot.movedOnRestDay
                    ? "Pas de séance prévue, et tu bouges quand même : bravo."
                    : "Pas de séance prévue aujourd'hui — profite de ta pause.")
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
            "\(TemperatureText.spoken(celsius: snapshot.weather.temperatureCelsius)), \(snapshot.weather.condition), "
                + snapshot.weather.advice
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
            // The sky's own symbol (#1310): a sun beside « Pluie » contradicted it.
            if let sky = snapshot.weather.sky {
                Image(systemName: sky.glyph)
                    .foregroundStyle(sky.tint)
            }
            Text("\(TemperatureText.figure(celsius: snapshot.weather.temperatureCelsius)) · \(snapshot.weather.condition)")
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .font(FouleeFont.footnote)
    }

    /// One main gesture on the whole width (#1207), the bell beside it all day
    /// (#1313): it used to vanish once the goal was met, so the row changed
    /// shape under the thumb.
    private var actionRow: some View {
        HStack(spacing: 10) {
            if let mirroring {
                PrimaryButton(title: "Séance en cours sur \(mirroring.name)", systemIcon: mirroring.icon, action: onStart)
            } else if canStartOnWatch {
                // The wrist first, because it records a *better* outing: real
                // HealthKit samples, heart rate, and the leg-by-leg split of
                // issue #265, none of which the phone can produce.
                StartOnWatchButton(sport: sport, state: watchStart, action: onStartOnWatch)
            } else {
                // « Démarrer » whatever the day (#1305): « Repartir » claimed an
                // outing the goal alone does not prove.
                PrimaryButton(title: "Démarrer · \(sport.label)", systemIcon: sport.icon, action: onStart)
                reminderMenu
            }
        }
    }

    /// The other actions, as links under the main button (#1207): none while
    /// an outing already runs. The same row all day (#1313), whatever the
    /// goal: the other device on the left when there is one, « Autre sport »
    /// on the right. The Bilan has its own doors further down the home.
    private var links: [HeroLink] {
        guard mirroring == nil else { return [] }
        let other = HeroLink(
            title: String(localized: "Autre sport"),
            icon: FouleeIcon.otherSport,
            identifier: TodayAccessibility.otherSport,
            action: onChooseSport
        )
        return [otherDevice, other].compactMap(\.self)
    }

    /// Where else the outing can start: the iPhone when « Démarrer » goes to
    /// the watch, the Garmin otherwise, nothing without either.
    private var otherDevice: HeroLink? {
        if canStartOnWatch {
            return HeroLink(title: String(localized: "Sur l'iPhone"), icon: FouleeIcon.play, action: onStart)
        }
        guard let garminName else { return nil }
        return HeroLink(title: String(localized: "Sur ma \(garminName)"), icon: FouleeIcon.watch) {
            isShowingGarminStart = true
        }
    }

    /// The pref says on, but iOS won't deliver anything.
    private var remindersBlocked: Bool { notificationsEnabled && notificationsDenied }

    private var reminderMenu: some View {
        Menu {
            // Nothing to put off once the goal is met (#1313): a snoozed
            // reminder would then nudge someone who has already moved.
            if !snapshot.hasWalkedToday {
                Section("Plus tard") {
                    Button {
                        snooze(30 * 60)
                    } label: {
                        Label("Dans 30 minutes", systemImage: FouleeIcon.clock)
                    }
                    Button {
                        snooze(60 * 60)
                    } label: {
                        Label("Dans 1 heure", systemImage: FouleeIcon.clock)
                    }
                }
            }
            if remindersBlocked {
                Button {
                    onOpenNotificationSettings()
                } label: {
                    Label("Autoriser dans Réglages", systemImage: FouleeIcon.settingsOutline)
                }
            }
            Button(role: notificationsEnabled ? .destructive : nil) {
                onToggleNotifications()
            } label: {
                Label(
                    notificationsEnabled ? "Désactiver les rappels" : "Activer les rappels",
                    systemImage: notificationsEnabled ? FouleeIcon.notificationsOffOutline : FouleeIcon.bellOutline
                )
            }
        } label: {
            Image(systemName: notificationsEnabled && !remindersBlocked ? FouleeIcon.bell : FouleeIcon.notificationsOff)
                .font(.system(size: 20))
                .foregroundStyle(bellStyle)
                .frame(width: 50, height: 50)
                .background(FouleeColor.subtleFill, in: Circle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Rappels de séance")
        .accessibilityValue(Text(bellAccessibilityValue))
        .accessibilityHint(
            snapshot.hasWalkedToday ? "Activer ou désactiver les rappels" : "Reporter le rappel ou activer les rappels"
        )
    }

}

extension TodayHeroCard {
    /// Put off, and felt (#919).
    fileprivate func snooze(_ interval: TimeInterval) {
        snoozes += 1
        onSnooze(interval)
    }
}

// MARK: - The chip and the bell

extension TodayHeroCard {
    /// « Sortie terminée » only after a session recorded today (#1305): the
    /// goal alone, reached by a watch counting housework, is « Objectif
    /// atteint ». A gym or pool session never says « sortie ».
    fileprivate var completionLabel: LocalizedStringResource {
        switch completion {
        case .recorded(isOuting: true): "Sortie terminée"
        case .recorded(isOuting: false): "Séance terminée"
        case .pending, .goalReached: "Objectif atteint"
        }
    }

    fileprivate var bellStyle: some ShapeStyle {
        if remindersBlocked { return AnyShapeStyle(FouleeColor.flame) }
        return notificationsEnabled ? AnyShapeStyle(.primary) : AnyShapeStyle(FouleeColor.secondaryText)
    }

    fileprivate var bellAccessibilityValue: LocalizedStringResource {
        if remindersBlocked { return "refusées dans Réglages" }
        return notificationsEnabled ? "activés" : "désactivés"
    }
}

// MARK: - What is left, and the window countdown

extension TodayHeroCard {
    /// What is left of the activity goal, and that the steps are already in
    /// when they are: the streak counts the minutes alone (#1083).
    private var minutesToGoText: some View {
        let left = Text(durationText(minutes: minutesToGo)).foregroundStyle(MetricID.minutes.labelTint)
        let spoken = spokenDurationText(minutes: minutesToGo)
        return Group {
            if snapshot.stepsMetMinutesLeft {
                Text("Pas atteints · encore \(left) pour l'objectif")
                    .accessibilityLabel("Pas atteints, encore \(spoken) d'activité pour l'objectif")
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
            Text("Créneau à \(start.clockText)")
                .font(FouleeFont.footnote)
                .foregroundStyle(FouleeColor.secondaryText)
        }
    }
}

// MARK: - Inside the ring, and its spoken value

extension TodayHeroCard {
    fileprivate var ringAccessibilityValue: Text {
        let steps = snapshot.steps.groupedText()
        let stepsGoal = snapshot.stepsGoal.groupedText()
        return Text("Pas \(steps) sur \(stepsGoal), activité \(snapshot.minutes) sur \(snapshot.minutesGoal) minutes")
    }

    @ViewBuilder
    fileprivate var ringCenter: some View {
        if snapshot.hasWalkedToday {
            VStack(spacing: 2) {
                Image(systemName: FouleeIcon.check)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(FouleeColor.accentMid)
                // Inside a 100 pt ring, a larger word runs over the stroke;
                // the ring's own label already reads it out.
                Text("Fait")
                    .font(FouleeFont.footnote.weight(.semibold))
                    .cappedTextSize()
            }
        } else {
            // The sport « Démarrer » starts, the last one done (#1027): a
            // strength or cycling user no longer sees a walker.
            Image(systemName: sport.icon)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(FouleeColor.accentMid)
        }
    }
}
