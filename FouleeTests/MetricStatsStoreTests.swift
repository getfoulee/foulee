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
            #expect(store.average == 12) // 60 over the 5 days since Monday, the empty ones included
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
            $0.date.now = friday
        } operation: {
            let store = MetricStatsStore(metric: .steps)
            store.range = .today
            await store.load()

            #expect(store.total == 5)
        }
    }

    @Test("The year draws one bar per month and keeps the days for its summary")
    func yearByMonth() async throws {
        let calendar = Calendar.iso8601Monday
        let november = try #require(calendar.date(from: DateComponents(year: 2023, month: 11, day: 17, hour: 12)))
        let days = try [(1, 1, 10.0), (1, 31, 20.0), (3, 5, 7.0), (11, 17, 3.0)].map { month, day, value in
            MetricPoint(date: try #require(calendar.date(from: DateComponents(year: 2023, month: month, day: day))), value: value)
        }
        await withDependencies {
            $0.healthMetrics.metricSeries = { _, _ in days }
            $0.date.now = november
        } operation: {
            let store = MetricStatsStore(metric: .steps)
            store.range = .year
            await store.load()

            #expect(store.bars.map(\.value) == [30, 7, 3])
            #expect(store.total == 40)
            // The best of the bars on screen, a month: 30 in January.
            #expect(store.best == 30)
            // 17 November is the year's 321st day.
            #expect(store.average == 40.0 / 321)
            #expect(store.chartSpan == CalendarPeriod.year.span(containing: november))

            store.range = .week
            await store.load()
            #expect(store.bars == store.points)
            #expect(store.chartSpan == nil)
        }
    }

    @Test("A touch on a month to come selects no bar, one on a month drawn selects it")
    func touchOnTheYear() async throws {
        let calendar = Calendar.iso8601Monday
        func day(_ month: Int, _ day: Int) throws -> Date {
            try #require(calendar.date(from: DateComponents(year: 2023, month: month, day: day, hour: 12)))
        }
        let days = [MetricPoint(date: try day(10, 2), value: 7), MetricPoint(date: try day(11, 3), value: 4)]
        let today = try day(11, 17)
        let toCome = try day(12, 15), thisMonth = try day(11, 28), lastMonth = try day(10, 20), tomorrow = try day(11, 18)
        await withDependencies {
            $0.healthMetrics.metricSeries = { _, _ in days }
            $0.date.now = today
        } operation: {
            let store = MetricStatsStore(metric: .steps)
            store.range = .year
            await store.load()

            #expect(store.bar(at: toCome) == nil)
            #expect(store.bar(at: thisMonth)?.value == 4)
            #expect(store.bar(at: lastMonth)?.value == 7)

            // The other ranges stop at today: a finger past the last bar
            // keeps it.
            store.range = .month
            await store.load()
            #expect(store.bar(at: tomorrow)?.value == 4)
        }
    }

    nonisolated private struct Boom: Error {}

    @Test("A failed read says so, and clears once the next read succeeds")
    func failureClearsOnNextSuccess() async {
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
            #expect(store.lastError?.step == .refresh)
            #expect(store.isEmpty)

            // Santé recovers (a pull to refresh after an unlock): the error
            // tells the last read, not the process lifetime.
            failing.set(false)
            await store.load()
            #expect(store.lastError == nil)
            #expect(store.total == 12)
        }
    }

    @Test("A failed read keeps the range's last chart, and never shows another range's")
    func failureKeepsOwnChartOnly() async {
        let failing = LockedRef(false)
        await withDependencies {
            $0.healthMetrics.metricSeries = { _, _ in
                if failing.value { throw Boom() }
                return self.points([10, 20])
            }
            $0.date.now = friday
        } operation: {
            let store = MetricStatsStore(metric: .steps)
            store.range = .week
            await store.load()

            failing.set(true)
            await store.load()
            #expect(store.lastError != nil)
            #expect(store.total == 30)

            // The month was never read: the week's bars are not its own.
            store.range = .month
            await store.load()
            #expect(store.lastError != nil)
            #expect(store.shownRange == .month)
            #expect(store.bars.isEmpty)
        }
    }
}
