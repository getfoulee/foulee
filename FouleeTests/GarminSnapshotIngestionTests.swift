import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// Ingestion: which snapshots earn the overlay slot, and what survives a
/// relaunch. `UserDefaults` is a per-test suite so nothing races the app's own.
@Suite("Garmin Connect IQ ingestion")
struct GarminSnapshotIngestionTests {
    private let calendar = Calendar.current
    /// Read once (#1493): a computed `now` could change day between two reads.
    private let now = referenceNoon

    private func snapshot(
        steps: Int,
        minutesAgo: Double = 1,
        daysAgo: Int = 0,
        generation: Int
    ) -> GarminDailySnapshot {
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
        return GarminDailySnapshot(
            steps: steps, distanceCm: 0, activeMinutes: 0, activeMinutesVigorous: 0,
            calories: 0, timestamp: day.addingTimeInterval(-minutesAgo * 60), generation: generation
        )
    }

    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let suiteName = "GarminSnapshotIngestionTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try body(defaults)
    }

    private func accept(
        _ snapshot: GarminDailySnapshot,
        _ defaults: UserDefaults
    ) -> GarminSnapshotIngestion.Outcome {
        GarminSnapshotIngestion.accept(snapshot, now: now, defaults: defaults, calendar: calendar)
    }

    @Test("A fresh snapshot becomes the overlay and survives a relaunch")
    func freshSnapshotIsStored() throws {
        try withDefaults { defaults in
            #expect(accept(snapshot(steps: 6_100, generation: 3), defaults) == .accepted)
            let stored = GarminSnapshotStore.read(now: now, from: defaults, calendar: calendar)
            #expect(stored?.steps == 6_100)
            #expect(GarminSnapshotStore.readFloor(now: now, from: defaults, calendar: calendar)?.steps == 6_100)
        }
    }

    @Test("An older generation is dropped: BLE reorders and redelivers")
    func olderGenerationIsDropped() throws {
        try withDefaults { defaults in
            #expect(accept(snapshot(steps: 6_100, generation: 3), defaults) == .accepted)
            #expect(accept(snapshot(steps: 2_000, generation: 2), defaults) == .superseded)
            #expect(GarminSnapshotStore.read(now: now, from: defaults, calendar: calendar)?.steps == 6_100)
        }
    }

    @Test("A snapshot already stale on arrival never becomes the overlay")
    func staleOnArrivalIsRejected() throws {
        try withDefaults { defaults in
            let horizonMinutes = GarminSnapshotOverlay.freshnessHorizon / 60
            let stale = snapshot(steps: 9_000, minutesAgo: horizonMinutes + 30, generation: 9)
            #expect(accept(stale, defaults) == .tooOld)
            #expect(GarminSnapshotStore.read(now: now, from: defaults, calendar: calendar) == nil)
            #expect(GarminSnapshotStore.readFloor(now: now, from: defaults, calendar: calendar) == nil)
        }
    }

    @Test("A snapshot from yesterday never becomes the overlay")
    func yesterdayIsRejected() throws {
        try withDefaults { defaults in
            #expect(accept(snapshot(steps: 14_000, daysAgo: 1, generation: 12), defaults) == .otherDay)
            #expect(GarminSnapshotStore.read(now: now, from: defaults, calendar: calendar) == nil)
        }
    }

    @Test("A stored snapshot that expired reads as nothing, and stops blocking")
    func expiredStoredSnapshotStopsBlocking() throws {
        try withDefaults { defaults in
            // Yesterday's record, written before midnight, with a high
            // generation. It must neither be read today…
            let yesterday = snapshot(steps: 14_000, daysAgo: 1, generation: 40)
            GarminSnapshotStore.write(yesterday, to: defaults)
            #expect(GarminSnapshotStore.read(now: now, from: defaults, calendar: calendar) == nil)

            // …nor keep a today snapshot out because its counter is lower —
            // which is also how a watch-side counter reset recovers.
            #expect(accept(snapshot(steps: 800, generation: 1), defaults) == .accepted)
            #expect(GarminSnapshotStore.read(now: now, from: defaults, calendar: calendar)?.steps == 800)
        }
    }

    // MARK: - Why a snapshot was refused (no logger in this target)

    @Test("The last verdict is kept, so a wrong watch clock isn't silent")
    func lastOutcomeIsRecorded() throws {
        try withDefaults { defaults in
            // Every snapshot from a watch whose clock runs an hour fast is
            // refused, forever, and nothing is logged: the store is the only
            // place that can say why.
            let ahead = snapshot(steps: 5_000, minutesAgo: -60, generation: 2)
            #expect(accept(ahead, defaults) == .clockAhead)
            #expect(GarminSnapshotStore.lastOutcome(from: defaults) == .clockAhead)

            #expect(accept(snapshot(steps: 5_000, generation: 3), defaults) == .accepted)
            #expect(GarminSnapshotStore.lastOutcome(from: defaults) == .accepted)
        }
    }

    // MARK: - The floor: counters never count down (the horizon doesn't end it)

    @Test("The floor outlives the freshness horizon — within the day")
    func floorSurvivesHorizonExpiry() throws {
        try withDefaults { defaults in
            #expect(accept(snapshot(steps: 7_400, generation: 6), defaults) == .accepted)
            let later = now.addingTimeInterval(GarminSnapshotOverlay.freshnessHorizon + 60 * 60)

            // The record can no longer speak for the ordering — but the day's
            // counters must not fall back to a Santé that hasn't synced.
            #expect(GarminSnapshotStore.read(now: later, from: defaults, calendar: calendar) == nil)
            #expect(GarminSnapshotStore.readFloor(now: later, from: defaults, calendar: calendar)?.steps == 7_400)
        }
    }

    @Test("The floor dies at local midnight, like every other overlay here")
    func floorDiesAtMidnight() throws {
        try withDefaults { defaults in
            #expect(accept(snapshot(steps: 12_000, generation: 6), defaults) == .accepted)
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
            #expect(GarminSnapshotStore.readFloor(now: tomorrow, from: defaults, calendar: calendar) == nil)
        }
    }

    @Test("A fresher snapshot raises the floor; Santé passing it takes the display back")
    func floorRisesAndYieldsToHealthKit() throws {
        try withDefaults { defaults in
            #expect(accept(snapshot(steps: 4_000, generation: 1), defaults) == .accepted)
            #expect(accept(snapshot(steps: 9_500, generation: 2), defaults) == .accepted)
            let floor = GarminSnapshotStore.readFloor(now: now, from: defaults, calendar: calendar)
            #expect(floor?.steps == 9_500)

            // No latch: the merge takes the larger of the two every pass, so
            // Garmin Connect syncing higher wins on the spot.
            let metrics = HealthMetrics(steps: 11_200, distanceKm: 8.9, activeMinutes: 55, activeCalories: 500)
            #expect(GarminSnapshotOverlay.merged(healthKit: metrics, overlay: floor).steps == 11_200)
        }
    }

    // MARK: - Widget reload budget

    @Test("The watch's five-minute cadence can't buy a reload every five minutes")
    func reloadIsThrottled() {
        let throttle = GarminSnapshotIngestion.reloadThrottle
        #expect(throttle == TimeInterval(WidgetRefresh.daytimeStepMinutes * 60))

        // First accepted snapshot of the process: nothing spent yet.
        #expect(GarminSnapshotIngestion.shouldReloadWidgets(countersMoved: true, lastReloadAt: nil, now: now))
        // The watch transmits *because* its metrics moved, so "the counters
        // changed" is true on nearly every push — the throttle is what keeps
        // this channel inside the 40-70 reloads/day WidgetKit grants.
        #expect(!GarminSnapshotIngestion.shouldReloadWidgets(
            countersMoved: true, lastReloadAt: now.addingTimeInterval(-throttle + 60), now: now
        ))
        #expect(GarminSnapshotIngestion.shouldReloadWidgets(
            countersMoved: true, lastReloadAt: now.addingTimeInterval(-throttle), now: now
        ))
        // Nothing moved: never worth a reload, throttle or not.
        #expect(!GarminSnapshotIngestion.shouldReloadWidgets(countersMoved: false, lastReloadAt: nil, now: now))
    }

    @Test("A reload stamp in the future doesn't wedge the channel")
    func futureReloadStampIsIgnored() throws {
        try withDefaults { defaults in
            GarminSnapshotIngestion.markReloaded(at: now.addingTimeInterval(3 * 60 * 60), defaults: defaults)
            #expect(GarminSnapshotIngestion.lastReloadAt(defaults: defaults, now: now) == nil)

            GarminSnapshotIngestion.markReloaded(at: now.addingTimeInterval(-60), defaults: defaults)
            #expect(GarminSnapshotIngestion.lastReloadAt(defaults: defaults, now: now) != nil)
        }
    }
}
