import Dependencies
import FouleeDomain
import FouleeHealth
import Foundation
import Testing
import UserNotifications
@testable import Foulee

/// The home's bell tells what iOS allows, not only the app's switch (#1586).
@MainActor
@Suite("Reminder bell")
struct ReminderBellTests {
    private static let now = referenceNoon

    @Test("The bell is on only when the switch is on and iOS delivers")
    func states() {
        #expect(BellState(switchedOn: true, permission: .allowed) == .on)
        #expect(BellState(switchedOn: true, permission: .notDetermined) == .unasked)
        #expect(BellState(switchedOn: true, permission: .denied) == .refused)
        // Not read yet: as the switch says, rather than a barred bell that flickers away.
        #expect(BellState(switchedOn: true, permission: .unknown) == .on)
        for permission in [NotificationPermission.unknown, .notDetermined, .denied, .allowed] {
            #expect(BellState(switchedOn: false, permission: permission) == .off)
        }
    }

    @Test("« Plus tard » is offered only when a reminder can arrive")
    func snoozeOffer() {
        #expect(BellState.on.canSnooze)
        #expect(!BellState.off.canSnooze)
        #expect(!BellState.unasked.canSnooze)
        #expect(!BellState.refused.canSnooze)
        #expect(BellState.unasked.isSwitchedOn)
        #expect(BellState.refused.isSwitchedOn)
        #expect(!BellState.off.isSwitchedOn)
    }

    /// A bell and its preferences, over a notifications client whose status
    /// and requests the test holds.
    private func withBell(
        status: LockedRef<UNAuthorizationStatus>,
        snoozed: LockedRef<[TimeInterval]> = LockedRef([]),
        _ body: (ReminderBell, UserPreferences) async throws -> Void
    ) async throws {
        let suiteName = "ReminderBellTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try await withDependencies {
            $0.date = .constant(Self.now)
            $0.location.access = { .granted }
            $0.motionActivity = MotionActivityClient(
                isAvailable: { true }, openStream: { _ in }, closeStream: {}, access: { .granted }
            )
            $0.healthWater = .testValue
            $0.notifications = NotificationsClient(
                requestAuthorization: {
                    status.set(.authorized)
                    return true
                },
                authorizationStatus: { status.value },
                replaceOutingReminders: { _ in },
                scheduleSnooze: { interval in snoozed.set(snoozed.value + [interval]) }
            )
        } operation: {
            try await body(ReminderBell(), UserPreferences(defaults: defaults))
        }
    }

    @Test("On a fresh install the bell says iOS was never asked, then turns on once allowed from its menu")
    func allowFromTheBell() async throws {
        try await withBell(status: LockedRef(.notDetermined)) { bell, preferences in
            preferences.notificationsEnabled = true
            await bell.access.refresh()
            #expect(bell.state(for: preferences) == .unasked)

            await bell.perform(.allow, preferences: preferences)

            #expect(bell.state(for: preferences) == .on)
        }
    }

    @Test("A reminder put off is confirmed with the hour it will fire")
    func snoozeConfirmed() async throws {
        let snoozed = LockedRef<[TimeInterval]>([])
        try await withBell(status: LockedRef(.authorized), snoozed: snoozed) { bell, preferences in
            preferences.notificationsEnabled = true

            await bell.perform(.snooze(1_800), preferences: preferences)

            #expect(snoozed.value == [1_800])
            #expect(bell.snoozedUntil == Self.now.addingTimeInterval(1_800))
        }
    }

    @Test("Nothing is put off nor confirmed with the reminders switched off, or refused by iOS")
    func snoozeRefused() async throws {
        let snoozed = LockedRef<[TimeInterval]>([])
        try await withBell(status: LockedRef(.authorized), snoozed: snoozed) { bell, preferences in
            preferences.notificationsEnabled = false
            await bell.perform(.snooze(1_800), preferences: preferences)
            #expect(bell.snoozedUntil == nil)
        }
        try await withBell(status: LockedRef(.denied), snoozed: snoozed) { bell, preferences in
            preferences.notificationsEnabled = true
            await bell.perform(.snooze(1_800), preferences: preferences)
            #expect(bell.snoozedUntil == nil)
            // Read again: the bell now says it is refused.
            #expect(bell.state(for: preferences) == .refused)
        }
        #expect(snoozed.value.isEmpty)
    }

    @Test("The menu's switch flips the reminders")
    func toggle() async throws {
        try await withBell(status: LockedRef(.authorized)) { bell, preferences in
            preferences.notificationsEnabled = true
            await bell.perform(.toggle, preferences: preferences)
            #expect(!preferences.notificationsEnabled)
            #expect(bell.state(for: preferences) == .off)
        }
    }
}
