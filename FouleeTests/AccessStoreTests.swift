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
        #expect(store.unasked == [.motion, .location])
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
        } operation: { AccessStore() }
        await store.refresh()
        #expect(store.unasked == [.motion])
        await store.ask(.motion)
        #expect(store.unasked.isEmpty)
        #expect(store.refused == [.motionDenied])
    }
}
