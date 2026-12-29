import Clocks
import Dependencies
import FouleeDomain
import FouleeLiveActivityModel
import Foundation
import Testing
@testable import Foulee

/// A heart-rate sensor paired with the iPhone (#1222): its reading is shown
/// while it is the wearer's, and belongs to one outing only.
@Suite("ActiveSessionStore sensors")
struct ActiveSessionStoreSensorTests {
    private static let start = Date(timeIntervalSince1970: 1_700_000_000)

    private func withOuting(_ body: (ActiveSessionStore, AsyncStream<HeartRateReading>.Continuation, LockedRef<Date>) async -> Void) async {
        let now = LockedRef(Self.start)
        let sensor = AsyncStream<HeartRateReading>.makeStream()
        await withDependencies {
            $0.date = DateGenerator { now.value }
            $0.continuousClock = TestClock()
            $0.liveHeartRate = LiveHeartRateClient { _ in sensor.stream }
        } operation: {
            let store = ActiveSessionStore()
            store.start(activity: .running)
            await body(store, sensor.continuation, now)
            store.reset()
        }
    }

    @Test("The reading is shown, told to the Lock Screen, then goes with its age")
    func readingExpires() async {
        await withOuting { store, sensor, now in
            #expect(store.heartRate == nil)
            sensor.yield(HeartRateReading(date: Self.start, bpm: 142))
            await waitUntil { store.heartRate == 142 }
            #expect(store.activityState(for: SessionRecord(startedAt: Self.start), isPaused: false).heartRate == 142)

            now.set(Self.start.addingTimeInterval(HeartRateReading.maximumAge + 1))
            #expect(store.heartRate == nil)
        }
    }

    @Test("A pause keeps listening, and the end forgets the reading")
    func listensAcrossAPause() async {
        await withOuting { store, sensor, _ in
            await store.pause()
            sensor.yield(HeartRateReading(date: Self.start, bpm: 96))
            await waitUntil { store.heartRate == 96 }
            await store.stop()
            #expect(store.heartRate == nil)
        }
    }

    @Test("A state written before the heart rate still decodes")
    func olderStateDecodes() throws {
        let older = #"{"timerBasis":0,"elapsed":60,"steps":10,"distanceKm":0.1}"#
        let state = try JSONDecoder().decode(SessionActivityState.self, from: Data(older.utf8))
        #expect(state.heartRate == nil)
    }
}
