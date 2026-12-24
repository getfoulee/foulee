import Dependencies
import FouleeDomain
import FouleeHealth
@testable import Foulee
import os
import Testing

@MainActor
struct AccessStoreTests {
    @Test("A sheet never answered is listed as to allow, not as refused")
    func unaskedIsNotRefused() async {
        let store = withDependencies {
            $0.location.access = { .notDetermined }
            $0.motionActivity = MotionActivityClient(
                isAvailable: { true }, openStream: { _ in }, closeStream: {}, access: { .notDetermined }
            )
            $0.healthWater = .testValue
        } operation: { AccessStore() }
        await store.refresh()
        #expect(store.refused == [])
        #expect(store.unasked == [.motion, .location, .notifications])
        #expect(store.notifications == .notDetermined)
    }

    @Test("Nothing is told about the notifications before they are read")
    func notificationsStartUnknown() {
        #expect(AccessStore().notifications == .unknown)
    }

    /// #1596: one source, so the home's two rows cannot disagree.
    @Test("Notifications cut in iOS are read with the other permissions, and are not to allow")
    func notificationsDenied() async {
        let store = withDependencies {
            $0.location.access = { .granted }
            $0.motionActivity = MotionActivityClient(
                isAvailable: { true }, openStream: { _ in }, closeStream: {}, access: { .granted }
            )
            $0.healthWater = .testValue
            $0.notifications.authorizationStatus = { .denied }
        } operation: { AccessStore() }
        await store.refresh()
        #expect(store.notifications == .denied)
        #expect(store.unasked.isEmpty)
        #expect(store.refused == [])
    }

    @Test("Asking for the notifications reads the status the prompt left")
    func askingNotifications() async {
        let answered = OSAllocatedUnfairLock(initialState: false)
        let store = withDependencies {
            $0.location.access = { .granted }
            $0.motionActivity = MotionActivityClient(
                isAvailable: { true }, openStream: { _ in }, closeStream: {}, access: { .granted }
            )
            $0.healthWater = .testValue
            $0.notifications.authorizationStatus = { answered.withLock { $0 } ? .authorized : .notDetermined }
            $0.notifications.requestAuthorization = {
                answered.withLock { $0 = true }
                return true
            }
        } operation: { AccessStore() }
        await store.refresh()
        #expect(store.unasked == [.notifications])
        await store.ask(.notifications)
        #expect(store.unasked.isEmpty)
        #expect(store.notifications == .allowed)
    }

    @Test("Asking raises the sheet, then reads the answer again")
    func askingRereads() async {
        let answered = OSAllocatedUnfairLock(initialState: false)
        let store = withDependencies {
            $0.location.access = { .granted }
            $0.motionActivity = MotionActivityClient(
                isAvailable: { true },
                openStream: { _ in },
                closeStream: {},
                access: { answered.withLock { $0 } ? .denied : .notDetermined },
                requestAccess: {
                    answered.withLock { $0 = true }
                    return .denied
                }
            )
            $0.healthWater = .testValue
            $0.notifications.authorizationStatus = { .authorized }
        } operation: { AccessStore() }
        await store.refresh()
        #expect(store.unasked == [.motion])
        await store.ask(.motion)
        #expect(store.unasked.isEmpty)
        #expect(store.refused == [.motionDenied])
    }
}
