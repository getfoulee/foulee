import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import UIKit

/// What the home's bell draws and offers: the app's own switch crossed with
/// what iOS allows. The switch alone said « activés » on an install iOS had
/// never asked, and offered « Plus tard » where no reminder could arrive.
nonisolated enum BellState: Equatable {
    /// Switched on, and iOS delivers.
    case on
    /// Switched off in Foulée.
    case off
    /// Switched on, but iOS's sheet was never answered: nothing arrives yet.
    case unasked
    /// Switched on, but refused in iOS's Settings.
    case refused

    /// A permission not read yet draws as the switch says, rather than a
    /// barred bell that flickers away.
    init(switchedOn: Bool, permission: NotificationPermission) {
        guard switchedOn else {
            self = .off
            return
        }
        switch permission {
        case .allowed, .unknown: self = .on
        case .notDetermined: self = .unasked
        case .denied: self = .refused
        }
    }

    var isSwitchedOn: Bool { self != .off }

    /// A reminder put off can arrive.
    var canSnooze: Bool { self == .on }
}

/// What the bell's menu asks.
nonisolated enum BellAction: Equatable {
    /// « Plus tard »: the reminder put off by so many seconds.
    case snooze(TimeInterval)
    /// « Activer / Désactiver les rappels ».
    case toggle
    /// « Autoriser les rappels »: iOS's own sheet, never answered so far.
    case allow
    /// « Autoriser dans Réglages »: iOS asks once, then only its Settings do.
    case openSettings
}

/// The bell of the home: what iOS allows, read from the source the Réglages
/// use, and the menu's actions.
@Observable
final class ReminderBell {
    let access = AccessStore()
    /// When the reminder just put off will fire, which the home confirms.
    /// `nil` when nothing was scheduled.
    private(set) var snoozedUntil: Date?

    @ObservationIgnored private let scheduler = OutingReminderScheduler()
    @ObservationIgnored @Dependency(\.openURL) private var openURL

    func state(for preferences: UserPreferences) -> BellState {
        BellState(switchedOn: preferences.notificationsEnabled, permission: access.notifications)
    }

    func perform(_ action: BellAction, preferences: UserPreferences) async {
        switch action {
        case .snooze(let interval):
            guard preferences.notificationsEnabled else { return }
            snoozedUntil = await scheduler.snooze(after: interval)
            // Refused meanwhile: the bell says so instead of confirming.
            if snoozedUntil == nil { await access.refresh() }
        case .toggle:
            preferences.notificationsEnabled.toggle()
        case .allow:
            await access.ask(.notifications)
            await scheduler.sync(with: preferences)
        case .openSettings:
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { await openURL(url) }
        }
    }

    /// Today's goal just reached: without a time slot, today's evening
    /// reminder moves to next week (#932).
    func goalReached(preferences: UserPreferences) async {
        await scheduler.sync(with: preferences, goalReachedToday: true)
    }
}

extension View {
    /// Reads what iOS allows each time the home comes back in front (the app
    /// reopened, a sheet closed: both can follow a change of permission), and
    /// confirms a reminder put off with the hour it will fire.
    func reminderBell(_ bell: ReminderBell, isFrontmost: Bool) -> some View {
        modifier(ReminderBellModifier(bell: bell, isFrontmost: isFrontmost))
    }
}

private struct ReminderBellModifier: ViewModifier {
    let bell: ReminderBell
    let isFrontmost: Bool
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task(id: isFrontmost && scenePhase == .active) {
                if isFrontmost, scenePhase == .active { await bell.access.refresh() }
            }
            .overlay(alignment: .top) { SnoozeToast(firesAt: bell.snoozedUntil) }
    }
}

/// « Rappel à 12:45 », felt and said aloud: shown only for a reminder iOS
/// took.
private struct SnoozeToast: View {
    let firesAt: Date?
    @State private var shown: Date?

    var body: some View {
        ZStack(alignment: .top) {
            if let shown {
                Label("Rappel à \(shown.clockText)", systemImage: FouleeIcon.done)
                    .toastCapsule(tint: FouleeColor.water)
            }
        }
        .sensoryFeedback(FouleeHaptic.success, trigger: shown) { _, now in now != nil }
        .task(id: firesAt) {
            guard let firesAt else { return }
            withAnimation(.spring(duration: 0.35)) { shown = firesAt }
            // The toast is not where VoiceOver's focus is: said aloud.
            AccessibilityNotification.Announcement(String(localized: "Rappel à \(firesAt.clockText)")).post()
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) { shown = nil }
        }
    }
}
