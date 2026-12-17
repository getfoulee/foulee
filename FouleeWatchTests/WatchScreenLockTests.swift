import Testing
@testable import FouleeWatch

/// « Verrouiller » in Contrôles (#1326): the water lock on demand, for any
/// sport, against rain, sweat and sleeves.
@Suite("Screen lock on the watch")
struct WatchScreenLockTests {
    @Test("« Verrouiller » locks the screen during a walk")
    func locksOnDemand() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        var locked = 0
        store.lockWater = { locked += 1 }
        await store.start(activity: .walking)
        #expect(locked == 0)

        store.lockScreen()

        #expect(locked == 1)
    }
}
