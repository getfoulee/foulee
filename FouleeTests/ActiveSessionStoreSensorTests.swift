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

    /// 3 m/s, 82 strides a minute.
    private func stride(at date: Date) -> RunningSensorReading {
        var reading = RunningSensorReading()
        reading.take(movement: Data([0, 0, 3, 82]), at: date)
        return reading
    }

    private func withFootPod(
        _ activity: SessionActivity, _ body: (ActiveSessionStore, LockedRef<Int>, LockedRef<Date>) async -> Void
    ) async {
        let now = LockedRef(Self.start)
        let connections = LockedRef(0)
        let reading = stride(at: Self.start)
        await withDependencies {
            $0.date = DateGenerator { now.value }
            $0.continuousClock = TestClock()
            $0.runningSensor = RunningSensorClient(
                chosen: { RunningSensor(id: UUID(1), name: "Stryd") },
                search: { AsyncStream { $0.finish() } },
                readings: { _ in
                    connections.set(connections.value + 1)
                    return AsyncStream { $0.yield(reading) }
                }
            )
        } operation: {
            let store = ActiveSessionStore()
            store.start(activity: activity)
            await body(store, connections, now)
            store.reset()
        }
    }

    @Test("A foot pod's pace is the run's while it speaks, then the iPhone's own again")
    func footPodPace() async {
        await withFootPod(.running) { store, _, now in
            await waitUntil { store.recentPace != nil }
            #expect(store.recentPace == 335)
            #expect(store.stride.stepsPerSecond.map { ($0 * 60).rounded() } == 164)
            now.set(Self.start.addingTimeInterval(RunningSensorReading.maximumAge + 1))
            #expect(store.recentPace == nil)
        }
    }

    @Test("A ride never connects to the foot pod")
    func rideLeavesTheFootPod() async {
        await withFootPod(.cycling) { _, connections, _ in
            await drainMainActor()
            #expect(connections.value == 0)
        }
    }

    @Test("The chosen foot pod is kept, then forgotten")
    func chosenSensorIsKept() throws {
        let defaults = try #require(UserDefaults(suiteName: "RunningSensor-\(UUID().uuidString)"))
        let pod = RunningSensor(id: UUID(1), name: "Stryd")
        RunningSensorStore.write(pod, to: defaults)
        #expect(RunningSensorStore.read(from: defaults) == pod)
        RunningSensorStore.write(nil, to: defaults)
        #expect(RunningSensorStore.read(from: defaults) == nil)
    }

    @Test("A state written before the heart rate still decodes")
    func olderStateDecodes() throws {
        let older = #"{"timerBasis":0,"elapsed":60,"steps":10,"distanceKm":0.1}"#
        let state = try JSONDecoder().decode(SessionActivityState.self, from: Data(older.utf8))
        #expect(state.heartRate == nil)
    }
}
