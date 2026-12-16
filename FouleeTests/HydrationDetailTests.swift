import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The Hydratation screen (issue #355): its week, its quick amounts, its store.
@Suite("Hydration detail")
struct HydrationDetailTests {
    /// ISO, Monday first, pinned to GMT.
    private var calendar: Calendar {
        var calendar = Calendar.iso8601Monday
        calendar.timeZone = .gmt
        return calendar
    }

    private var saturday: Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 15))!
    }

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: saturday))!
    }

    // MARK: - Store

    @Test("Today's glasses come newest first")
    func samplesNewestFirst() async {
        let morning = WaterSample(id: UUID(), date: day(0).addingTimeInterval(8 * 3_600), milliliters: 250, sourceName: "Foulée")
        let noon = WaterSample(id: UUID(), date: day(0).addingTimeInterval(12 * 3_600), milliliters: 500, sourceName: "Apple Watch")
        let now = saturday
        await withDependencies {
            $0.date = .constant(now)
            var client = HealthWaterClient.testValue
            client.waterToday = { [morning, noon] }
            $0.healthWater = client
        } operation: {
            let store = HydrationDetailStore()
            await store.load(goalML: 2_000)

            #expect(store.samples == [noon, morning])
        }
    }

    @Test("The screen reads today's glasses and the week in one go")
    func storeLoads() async {
        let glass = WaterSample(id: UUID(), date: saturday, milliliters: 250, sourceName: "Foulée")
        let asked = LockedRef<[Int]>([])
        let now = saturday
        let today = day(0)
        await withDependencies {
            $0.date = .constant(now)
            var client = HealthWaterClient.testValue
            client.waterToday = { [glass] }
            client.waterSeries = { daysBack in
                asked.set(asked.value + [daysBack])
                return [MetricPoint(date: today, value: 250)]
            }
            $0.healthWater = client
        } operation: {
            let store = HydrationDetailStore()
            await store.load(goalML: 2_000)

            #expect(store.samples == [glass])
            #expect(asked.value == [7])
            // The whole week is drawn: the days lived and those still to come.
            let lived = store.history?.days.count ?? 0
            let toCome = store.history?.daysToCome.count ?? 0
            #expect(lived + toCome == 7)
            #expect(store.lastError == nil)
        }
    }

    @Test("A refused read is said, not shown as an empty week")
    func storeFailure() async {
        nonisolated struct Refused: Error {}
        await withDependencies {
            var client = HealthWaterClient.testValue
            client.waterToday = { throw Refused() }
            $0.healthWater = client
        } operation: {
            let store = HydrationDetailStore()
            await store.load(goalML: 2_000)

            #expect(store.history == nil)
            #expect(store.lastError != nil)
        }
    }
}
