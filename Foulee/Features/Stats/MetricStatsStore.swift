import Dependencies
import FouleeDomain
import Foundation
import Observation

/// The three temporalities the per-metric stats screen charts.
enum MetricRange: String, CaseIterable, Identifiable, Sendable {
    case today
    case week
    case month
    case year

    var id: String { rawValue }

    /// Named as the Bilan names its periods (#1316): Jour, Semaine, Mois,
    /// Année — never « Auj. », which VoiceOver also spelled out (#1024).
    var label: LocalizedStringResource {
        switch self {
        case .today: "Jour"
        case .week: "Semaine"
        case .month: "Mois"
        case .year: "Année"
        }
    }

    /// The Bilan this range opens from the minutes' statistics (#1316): the
    /// month for the month, the week otherwise.
    var recapKind: RecapPeriod.Kind {
        self == .month ? .month : .week
    }

    /// The calendar period a daily range covers (#1026): Monday, the 1st or
    /// 1 January to today, as on the home and in the Bilan. `nil` for today,
    /// read by the hour.
    var period: CalendarPeriod? {
        switch self {
        case .today: nil
        case .week: .week
        case .month: .month
        case .year: .year
        }
    }
}

/// Loads one `MetricID`'s series for the active range (hourly for today,
/// daily otherwise) and derives the bars and the headline summary. `load()`
/// is the one boundary where a failed read becomes a `FailureNotice`.
@Observable
final class MetricStatsStore {
    /// One range's read: its points and the day it was read on.
    private struct Read {
        var points: [MetricPoint]
        var day: Date
    }

    let metric: MetricID
    /// The hours of today, or the days of the period: what the summary counts.
    private(set) var points: [MetricPoint] = []
    /// What the chart draws: `points`, or one bar per month for the year,
    /// where 365 bars are under a point wide.
    private(set) var bars: [MetricPoint] = []
    private(set) var isLoading = false
    /// The last read's failure, until a read succeeds.
    private(set) var lastError: FailureNotice?
    var range: MetricRange = .week
    /// The range `points` belong to: `range` once its read is in, the one
    /// before until then (#918). The chart and its summary read this one.
    private(set) var shownRange: MetricRange = .week

    /// The day `points` were read on.
    @ObservationIgnored private var shownDay = Date.distantPast
    /// Each range's last read (#918): going back to a range shows it at once,
    /// and the read that follows only refreshes it.
    @ObservationIgnored private var cache: [MetricRange: Read] = [:]

    @ObservationIgnored
    @Dependency(\.healthMetrics) private var healthMetrics
    @ObservationIgnored
    @Dependency(\.date) private var date

    init(metric: MetricID) {
        self.metric = metric
    }

    /// The range's series. Until it arrives, the chart keeps what it showed,
    /// this range's last read or the previous range's (#918), so changing
    /// range never puts a loading indicator in its place. A read that fails
    /// keeps this range's last read on screen and never shows another
    /// range's as its own.
    func load() async {
        let requested = range
        if let cached = cache[requested] {
            show(cached, for: requested)
        }
        isLoading = true
        defer { isLoading = false }
        let today = date.now
        do {
            let read = Read(points: try await series(for: requested, today: today), day: today)
            // A range left meanwhile keeps its read for later, without showing it.
            cache[requested] = read
            guard requested == range else { return }
            show(read, for: requested)
            lastError = nil
        } catch {
            guard requested == range else { return }
            if cache[requested] == nil {
                show(Read(points: [], day: today), for: requested)
            }
            lastError = FailureNotice(.refresh, error: error)
        }
    }

    private func series(for range: MetricRange, today: Date) async throws -> [MetricPoint] {
        guard let period = range.period else { return try await healthMetrics.hourlyToday(metric) }
        let start = period.start(containing: today)
        return try await healthMetrics.metricSeries(metric, period.daysSoFar(at: today))
            .filter { $0.date >= start }
    }

    private func show(_ read: Read, for range: MetricRange) {
        points = read.points
        bars = range == .year ? read.points.monthlyTotals() : read.points
        shownRange = range
        shownDay = read.day
    }

    /// Whether there is a chart to keep on screen while a range is read.
    var hasChart: Bool { !points.isEmpty }

    /// The year's twelve months on the X axis, the ones to come included;
    /// `nil` for the other ranges, which stop at today.
    var chartSpan: ClosedRange<Date>? {
        shownRange == .year ? CalendarPeriod.year.span(containing: shownDay) : nil
    }

    /// The bar the finger is on at `date`. The year's axis runs to December:
    /// a month to come has no bar, and must not light the current one.
    func bar(at date: Date) -> MetricPoint? {
        guard let bar = bars.bucket(containing: date) else { return nil }
        guard shownRange != .year || Calendar.iso8601Monday.isDate(date, equalTo: bar.date, toGranularity: .month) else {
            return nil
        }
        return bar
    }

    // MARK: - Summary (pure, derived from `points`)

    /// Sum across all buckets: today's total, or the period's.
    var total: Double { points.reduce(0) { $0 + $1.value } }

    /// Mean per day of the period elapsed so far, today and the empty days
    /// included. Zero for today, which has no days.
    var average: Double {
        guard let period = shownRange.period else { return 0 }
        return points.average(overDays: period.daysSoFar(at: shownDay))
    }

    /// The tallest bar: the best hour today, the best month over the year,
    /// the best day otherwise.
    var best: Double { bars.map(\.value).max() ?? 0 }

    var isEmpty: Bool { points.allSatisfy { $0.value == 0 } }
}
