import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// What the top of the home draws.
struct HeroState {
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
    /// Where a start asked of the watch stands (#911).
    var watchStart = WatchStart.idle
    /// What « Démarrer » starts: the last sport (#743).
    var sport: SessionActivity = .walking
    var notificationsEnabled: Bool
    /// System permission is denied: the pref alone would lie ("activés" while
    /// iOS delivers nothing), so the bell surfaces the real state instead.
    var notificationsDenied: Bool
}

/// What the top of the home asks of its screen.
enum HeroAction {
    /// « Démarrer », on the iPhone; with an outing on the wrist, its screen.
    case start
    case startOnWatch
    /// « Autre sport »: the picker, favourites first.
    case chooseSport
    /// « Sur ma Forerunner »'s sheet (#1207).
    case showGarminStart
    /// « Plus tard »: the reminder put off by so many seconds.
    case snooze(TimeInterval)
    case toggleNotifications
    case openNotificationSettings
    /// Whether the main button is on screen: once it is not, the start
    /// capsule takes its place at the bottom (#1210).
    case startVisibilityChanged(Bool)
    /// A figure of the goal card touched: its statistics (#1607).
    case selectMetric(MetricID)
}

/// The top of the Today screen under its header (#1413): the goal's message
/// and its two tracks on the Encre card, then « Démarrer · [sport] », the
/// bell, the device and « Autre sport ». The message follows the day:
/// minutes left, a rest day, the goal reached with a session recorded
/// (« Sortie terminée ») or without (« Objectif atteint », #1305).
/// The bell next to the primary CTA opens a menu to snooze the reminder
/// or flip the global notifications toggle without leaving the screen.
///
/// The copy is activity-neutral on purpose (#222): the card is read every
/// day, and naming one activity is what made a runner feel the app wasn't
/// for them. Only the main button names a sport, the one it starts (#743).
/// "Séance" names any session; "sortie" only one done outdoors
/// (`SportDescriptor.isOuting`, #1297).
struct TodayHeroCard: View {
    var state: HeroState
    /// Where the minutes' and the steps' statistics zoom from (#918).
    var zoom: Namespace.ID?
    var onAction: (HeroAction) -> Void

    /// Bumped each time a goal is met while the card is on screen (#368): it
    /// replays the burst and the haptic, both keyed on it.
    /// The app's clock: the countdown reads it, so a capture can pin it.
    @Dependency(\.date) private var date
    @State private var celebrations = 0
    /// Reminders put off, for their haptic (#919).
    @State private var snoozes = 0

    var body: some View {
        VStack(spacing: 16) {
            GoalTrackCard(
                minutes: .todayMinutes(state.snapshot),
                steps: .todaySteps(state.snapshot),
                zoom: zoom,
                onSelect: selectMetric
            ) {
                message
            }
            .overlay {
                if celebrations > 0 {
                    CelebrationBurst(radius: 100)
                        .id(celebrations)
                }
            }
            VStack(spacing: 6) {
                actionRow
                    // Half of it gone and the capsule shows: the two never
                    // offer the start at once.
                    .onScrollVisibilityChange(threshold: 0.5) { onAction(.startVisibilityChanged($0)) }
                if !links.isEmpty {
                    HeroLinkRow(links: links)
                }
            }
        }
        .sensoryFeedback(.success, trigger: celebrations)
        .sensoryFeedback(FouleeHaptic.success, trigger: snoozes)
        // Only a change counts: a goal already met when the home opens was
        // celebrated when it happened, not again on every launch.
        .onChange(of: DailyGoals(state.snapshot)) { old, new in
            if new.closesARing(since: old) { celebrations += 1 }
        }
    }

    /// One main gesture on the whole width (#1207), the bell beside it all day
    /// (#1313): it used to vanish once the goal was met, so the row changed
    /// shape under the thumb.
    private var actionRow: some View {
        HStack(spacing: 12) {
            if let mirroring = state.mirroring {
                PrimaryButton(title: "Séance en cours sur \(mirroring.name)", systemIcon: mirroring.icon) { onAction(.start) }
            } else if state.canStartOnWatch {
                // The wrist first, because it records a *better* outing: real
                // HealthKit samples, heart rate, and the leg-by-leg split of
                // issue #265, none of which the phone can produce.
                StartOnWatchButton(sport: state.sport, state: state.watchStart) { onAction(.startOnWatch) }
            } else {
                // « Démarrer » whatever the day (#1305): « Repartir » claimed an
                // outing the goal alone does not prove.
                PrimaryButton(title: state.sport.startTitle, systemIcon: FouleeIcon.play) { onAction(.start) }
            }
            // Beside every main button (ADR 0035, D2; #1472): with a watch
            // too, « Plus tard » and the switch have no other home.
            reminderMenu
        }
    }

    /// The other actions, as links under the main button (#1207): none while
    /// an outing already runs. The same row all day (#1313), whatever the
    /// goal: the other device on the left when there is one, « Autre sport »
    /// on the right. The Bilan has its own doors further down the home.
    private var links: [HeroLink] {
        guard state.mirroring == nil else { return [] }
        let other = HeroLink(
            title: String(localized: "Autre sport"),
            icon: FouleeIcon.otherSport,
            identifier: TodayAccessibility.otherSport,
            action: { onAction(.chooseSport) }
        )
        return [otherDevice, other].compactMap(\.self)
    }

    /// Where else the outing can start: the iPhone when « Démarrer » goes to
    /// the watch, the Garmin otherwise, nothing without either.
    private var otherDevice: HeroLink? {
        if state.canStartOnWatch {
            return HeroLink(title: String(localized: "Sur l'iPhone"), icon: FouleeIcon.phone) { onAction(.start) }
        }
        guard let garminName = state.garminName else { return nil }
        return HeroLink(title: String(localized: "Sur ma \(garminName)"), icon: FouleeIcon.watch) {
            onAction(.showGarminStart)
        }
    }

    /// The pref says on, but iOS won't deliver anything.
    private var remindersBlocked: Bool { state.notificationsEnabled && state.notificationsDenied }

    private var reminderMenu: some View {
        Menu {
            // Nothing to put off once the goal is met (#1313): a snoozed
            // reminder would then nudge someone who has already moved.
            if !state.snapshot.hasWalkedToday {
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
                    onAction(.openNotificationSettings)
                } label: {
                    Label("Autoriser dans Réglages", systemImage: FouleeIcon.settingsOutline)
                }
            }
            Button(role: state.notificationsEnabled ? .destructive : nil) {
                onAction(.toggleNotifications)
            } label: {
                Label(
                    state.notificationsEnabled ? "Désactiver les rappels" : "Activer les rappels",
                    systemImage: state.notificationsEnabled ? FouleeIcon.notificationsOffOutline : FouleeIcon.bellOutline
                )
            }
        } label: {
            RoundActionCircle(
                systemImage: state.notificationsEnabled && !remindersBlocked ? FouleeIcon.bellOutline : FouleeIcon.notificationsOffOutline,
                size: .regular,
                glyph: bellStyle
            )
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Rappels de séance")
        .accessibilityValue(Text(bellAccessibilityValue))
        .accessibilityHint(
            state.snapshot.hasWalkedToday ? "Activer ou désactiver les rappels" : "Reporter le rappel ou activer les rappels"
        )
    }

}

extension TodayHeroCard {
    fileprivate func selectMetric(_ metric: MetricID) {
        onAction(.selectMetric(metric))
    }

    /// Put off, and felt (#919).
    fileprivate func snooze(_ interval: TimeInterval) {
        snoozes += 1
        onAction(.snooze(interval))
    }
}

// MARK: - The bell

extension TodayHeroCard {
    fileprivate var bellStyle: AnyShapeStyle {
        if remindersBlocked { return AnyShapeStyle(FouleeColor.minutesText) }
        return AnyShapeStyle(state.notificationsEnabled ? FouleeColor.ink : FouleeColor.secondaryText)
    }

    fileprivate var bellAccessibilityValue: LocalizedStringResource {
        if remindersBlocked { return "refusées dans Réglages" }
        return state.notificationsEnabled ? "activés" : "désactivés"
    }
}

// MARK: - The goal's message

extension TodayHeroCard {
    /// The day in large over the tracks, what it means under it, and the
    /// slot's countdown above them when there is one.
    ///
    /// Drawn again every minute (#1473): the countdown moves with the clock,
    /// not only when the day's figures change.
    fileprivate var message: some View {
        TimelineView(.everyMinute) { _ in
            messageBody(now: date.now)
        }
    }

    private func messageBody(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if case .minutesLeft = goalMessage, let countdown = countdownLabel(now: now) {
                Text(countdown)
                    .font(FouleeFont.headline)
                    .foregroundStyle(FouleeColor.pausing)
            }
            Text(title)
                .scaledDisplayFont(size: 40)
                .foregroundStyle(FouleeColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(FouleeFont.body)
                .foregroundStyle(FouleeColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spokenMessage(now: now)))
        .accessibilityAddTraits(.isHeader)
    }

    fileprivate var goalMessage: TodayGoalMessage { TodayGoalMessage(state.snapshot, completion: state.completion) }

    private var title: LocalizedStringResource {
        switch goalMessage {
        case .minutesLeft(let left): "Encore \(durationText(minutes: left))"
        case .restDay: "Jour de repos"
        case .reached(let completion, _): Self.completionLabel(completion)
        }
    }

    private var subtitle: LocalizedStringResource {
        switch goalMessage {
        case .minutesLeft: "pour atteindre ton objectif"
        case .restDay(let moved):
            moved ? "Pas de séance prévue, et tu bouges quand même : bravo." : "Pas de séance prévue aujourd'hui — profite de ta pause."
        case .reached(_, let minutes): "Bravo, \(durationText(minutes: minutes)) d'activité"
        }
    }

    /// The figures said in words: « 12 minutes », not « 12 min ».
    private func spokenMessage(now: Date) -> String {
        var parts: [String] = []
        if case .minutesLeft = goalMessage, let countdown = countdownLabel(now: now) {
            parts.append(String(localized: countdown))
        }
        switch goalMessage {
        case .minutesLeft(let left):
            parts.append(String(localized: "Encore \(spokenDurationText(minutes: left)) d'activité"))
        case .restDay:
            parts += [String(localized: title), String(localized: subtitle)]
        case .reached(_, let minutes):
            parts += [String(localized: title), String(localized: "Bravo, \(spokenDurationText(minutes: minutes)) d'activité")]
        }
        return parts.joined(separator: ", ")
    }

    /// « Sortie terminée » only after a session recorded today (#1305): the
    /// goal alone, reached by a watch counting housework, is « Objectif
    /// atteint ». A gym or pool session never says « sortie ».
    fileprivate static func completionLabel(_ completion: DayCompletion) -> LocalizedStringResource {
        switch completion {
        case .recorded(isOuting: true): "Sortie terminée"
        case .recorded(isOuting: false): "Séance terminée"
        case .pending, .goalReached: "Objectif atteint"
        }
    }

    /// Minutes between `now` and `snapshot.walkWindowStart` (today).
    /// Negative when the window already opened today, `nil` without one.
    private func minutesUntilWindow(now: Date) -> Int? {
        guard let start = state.snapshot.walkWindowStart else { return nil }
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = start.hour
        components.minute = start.minute
        guard let windowStart = calendar.date(from: components) else { return nil }
        return Int(windowStart.timeIntervalSince(now) / 60)
    }

    /// "Départ dans …" counts down to the window, the same one whatever the
    /// user does inside it (#222). Nothing without a time slot (#931): the
    /// message already names the day's goal.
    private func countdownLabel(now: Date) -> LocalizedStringResource? {
        guard let minutes = minutesUntilWindow(now: now) else { return nil }
        if minutes <= 0 { return "C'est l'heure de bouger" }
        return "Départ dans \(durationText(minutes: minutes))"
    }
}
