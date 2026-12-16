import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

@Suite("MetricStatsStore")
struct MetricStatsStoreTests {
    // Nonisolated: the stubbed HealthKit closures call it.
    nonisolated private func points(_ values: [Double]) -> [MetricPoint] {
        values.enumerated().map { index, value in
            MetricPoint(
                date: Date(timeIntervalSince1970: 1_700_000_000 + Double(index) * 86_400),
                value: value
            )
        }
    }

    /// The last point of `points`, a Friday: Tuesday 14 November 2023 is the
    /// first.
    private let friday = Date(timeIntervalSince1970: 1_700_000_000 + 3 * 86_400)

    /// #1026: « Semaine » is the week since Monday, as on the home and in the
    /// Bilan, so a day before it is not counted.
    @Test("Week range totals Monday to today, never a day before")
    func weekIsCalendarWeek() async {
        let asked = LockedRef(0)
        let series = [MetricPoint(date: Date(timeIntervalSince1970: 1_700_000_000 - 2 * 86_400), value: 99)] + points([10, 20])
        await withDependencies {
            $0.healthMetrics.metricSeries = { _, daysBack in
                asked.set(daysBack)
                return series
            }
            $0.date.now = friday
        } operation: {
            let store = MetricStatsStore(metric: .steps)
            store.range = .week
            await store.load()
            #expect(asked.value == 5)
            #expect(store.total == 30)
        }
    }

    @Test("Week range loads the daily series and derives total / average / best")
    func weekSummary() async {
        let series = points([10, 0, 20, 30])
        await withDependencies {
            $0.healthMetrics.metricSeries = { _, _ in series }
            $0.date.now = friday
        } operation: {
            let store = MetricStatsStore(metric: .minutes)
            store.range = .week
            await store.load()

            #expect(store.total == 60)
            #expect(store.best == 30)
            #expect(store.average == 20) // 60 over 3 non-empty buckets
            #expect(store.isEmpty == false)
        }
    }

    /// #918: changing range never empties the chart, and coming back to a
    /// range shows its last read before the new one lands.
    @Test("Each range keeps its read, and the chart says which range it shows")
    func rangeCache() async {
        let reads = LockedRef(0)
        await withDependencies {
            $0.healthMetrics.metricSeries = { _, daysBack in
                reads.set(reads.value + 1)
                // Friday 17 November: the week's fifth day, the month's 17th.
                return self.points(daysBack == 5 ? [10, 20] : [5])
            }
            $0.date.now = friday
        } operation: {
            let store = MetricStatsStore(metric: .minutes)
            store.range = .week
            await store.load()
            store.range = .month
            await store.load()
            #expect(store.total == 5)
            #expect(store.shownRange == .month)

            store.range = .week
            await store.load()
            #expect(store.total == 30)
            #expect(store.shownRange == .week)
            #expect(reads.value == 3)
        }
    }

    @Test("Empty series → isEmpty with a zeroed summary")
    func emptySummary() async {
        await withDependencies {
            $0.healthMetrics.metricSeries = { _, _ in [] }
            $0.date.now = friday
        } operation: {
            let store = MetricStatsStore(metric: .steps)
            store.range = .month
            await store.load()

            #expect(store.isEmpty)
            #expect(store.total == 0)
            #expect(store.average == 0)
            #expect(store.best == 0)
        }
    }

    @Test("Today range pulls the hourly series, not the daily one")
    func todayUsesHourly() async {
        await withDependencies {
            $0.healthMetrics.hourlyToday = { _ in self.points([2, 3]) }
            $0.healthMetrics.metricSeries = { _, _ in self.points([999]) }
        } operation: {
            let store = MetricStatsStore(metric: .steps)
            store.range = .today
            await store.load()

            #expect(store.total == 5)
        }
    }

    @Test("A transient failure clears once the next load succeeds")
    func transientErrorClearsOnNextSuccess() async {
        nonisolated struct Boom: Error, LocalizedError {
            var errorDescription: String? { "Santé indisponible" }
        }
        let failing = LockedRef(true)
        await withDependencies {
            $0.healthMetrics.metricSeries = { _, _ in
                if failing.value { throw Boom() }
                return self.points([12])
            }
            $0.date.now = friday
        } operation: {
            let store = MetricStatsStore(metric: .minutes)
            store.range = .week
            await store.load()
            #expect(store.lastError == "Santé indisponible")

            // HealthKit recovers (e.g. pull-to-refresh after an unlock): the
            // error must reflect the current pass, not the process lifetime.
            failing.set(false)
            await store.load()
            #expect(store.lastError == nil)
            #expect(store.total == 12)
        }
    }
}
