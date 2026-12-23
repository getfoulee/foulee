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

    /// Runs `body` against a throwaway suite, so nothing leaks into `.standard`.
    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let suiteName = "GarminPendingOutingStoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try body(defaults)
    }

    @Test("A summary delivered twice is kept once, across reads")
    func addsOnce() throws {
        try withDefaults { defaults in
            GarminPendingOutingStore.add(Self.outing, to: defaults)
            GarminPendingOutingStore.add(Self.outing, to: defaults)
            #expect(GarminPendingOutingStore.read(from: defaults) == [Self.outing])
        }
    }

    @Test("Once Santé has the outing, the store lets it go")
    func dropsCoveredOutings() throws {
        try withDefaults { defaults in
            GarminPendingOutingStore.add(Self.outing, to: defaults)
            let later = Self.noon.addingTimeInterval(7_200)
            #expect(GarminPendingOutingStore.remaining(healthKitWorkouts: [], now: later, defaults: defaults) == [Self.outing])

            let garminConnect = ActiveMinutes.WorkoutInterval(start: Self.noon, duration: 1_790)
            #expect(GarminPendingOutingStore.remaining(healthKitWorkouts: [garminConnect], now: later, defaults: defaults).isEmpty)
            #expect(GarminPendingOutingStore.read(from: defaults).isEmpty)
        }
    }

    /// The SDK's queue adds while a HealthKit read prunes (#779): every prune
    /// here writes, since an outing Santé covers is added again each round, and
    /// no outing added alongside may be lost.
    @Test("Adding and pruning at the same time loses no outing")
    func concurrentAddAndPrune() throws {
        try withDefaults { defaults in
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

            // UserDefaults is thread-safe, which is what this test leans on;
            // the box only says so to the compiler.
            let shared = UncheckedSendableBox(defaults)
            DispatchQueue.concurrentPerform(iterations: rounds * 2) { index in
                if index.isMultiple(of: 2) {
                    GarminPendingOutingStore.add(outings[index / 2], to: shared.value)
                } else {
                    GarminPendingOutingStore.add(covered, to: shared.value)
                    _ = GarminPendingOutingStore.remaining(
                        healthKitWorkouts: [garminConnect], now: now, defaults: shared.value
                    )
                }
            }

            let kept = GarminPendingOutingStore.remaining(healthKitWorkouts: [garminConnect], now: now, defaults: defaults)
            #expect(kept == outings)
        }
    }
}
