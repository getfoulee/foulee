import FouleeDomain
import Foundation
import Testing
@testable import Foulee

@Suite("Garmin pending outing store")
struct GarminPendingOutingStoreTests {
    private static let noon = Date(timeIntervalSince1970: 1_760_961_600)

    private static let outing = GarminSessionSummary(
        activity: .running,
        startedAt: noon,
        endedAt: noon.addingTimeInterval(1_800),
        durationSeconds: 1_800,
        distanceMeters: 5_000,
        steps: 5_200
    )

    @Test("A summary delivered twice is kept once, across reads")
    func addsOnce() async throws {
        try await withSessionData { storage, _ in
            GarminPendingOutingStore.add(Self.outing, to: storage)
            GarminPendingOutingStore.add(Self.outing, to: storage)
            #expect(GarminPendingOutingStore.read(from: storage) == [Self.outing])
        }
    }

    @Test("Once Santé has the outing, the store lets it go")
    func dropsCoveredOutings() async throws {
        try await withSessionData { storage, _ in
            GarminPendingOutingStore.add(Self.outing, to: storage)
            let later = Self.noon.addingTimeInterval(7_200)
            #expect(GarminPendingOutingStore.remaining(healthKitWorkouts: [], now: later, storage: storage) == [Self.outing])

            let garminConnect = ActiveMinutes.WorkoutInterval(start: Self.noon, duration: 1_790)
            #expect(GarminPendingOutingStore.remaining(healthKitWorkouts: [garminConnect], now: later, storage: storage).isEmpty)
            #expect(GarminPendingOutingStore.read(from: storage).isEmpty)
        }
    }

    @Test("A file that cannot be read is not an empty list: no add nor prune is written over it (#1705)")
    func unreadableFileStaysIntact() async throws {
        try await withSessionData { storage, _ in
            GarminPendingOutingStore.add(Self.outing, to: storage)
            let file = storage.directory.appending(path: "garmin-pending-outings.json").path(percentEncoded: false)
            var other = Self.outing
            other.startedAt = Self.noon.addingTimeInterval(3_600)
            other.endedAt = other.startedAt.addingTimeInterval(1_800)

            try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file)
            GarminPendingOutingStore.add(other, to: storage)
            #expect(GarminPendingOutingStore.read(from: storage).isEmpty)

            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file)
            #expect(GarminPendingOutingStore.read(from: storage) == [Self.outing])
        }
    }

    /// The SDK's queue adds while a HealthKit read prunes (#779): every prune
    /// here writes, since an outing Santé covers is added again each round, and
    /// no outing added alongside may be lost.
    @Test("Adding and pruning at the same time loses no outing")
    func concurrentAddAndPrune() async throws {
        try await withSessionData { storage, _ in
            let rounds = 200
            let covered = GarminSessionSummary(
                activity: .walking,
                startedAt: Self.noon.addingTimeInterval(-86_400),
                endedAt: Self.noon.addingTimeInterval(-84_600),
                durationSeconds: 1_800,
                distanceMeters: 2_000,
                steps: 2_500
            )
            let garminConnect = ActiveMinutes.WorkoutInterval(start: covered.startedAt, duration: 1_800)
            let now = Self.noon.addingTimeInterval(Double(rounds + 1) * 3_600)
            let outings = (0..<rounds).map { round in
                var outing = Self.outing
                outing.startedAt = Self.noon.addingTimeInterval(Double(round) * 3_600)
                outing.endedAt = outing.startedAt.addingTimeInterval(1_800)
                return outing
            }

            DispatchQueue.concurrentPerform(iterations: rounds * 2) { index in
                if index.isMultiple(of: 2) {
                    GarminPendingOutingStore.add(outings[index / 2], to: storage)
                } else {
                    GarminPendingOutingStore.add(covered, to: storage)
                    _ = GarminPendingOutingStore.remaining(healthKitWorkouts: [garminConnect], now: now, storage: storage)
                }
            }

            let kept = GarminPendingOutingStore.remaining(healthKitWorkouts: [garminConnect], now: now, storage: storage)
            #expect(kept == outings)
        }
    }
}
