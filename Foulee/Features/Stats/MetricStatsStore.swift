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
/// daily for week/month) and derives the headline summary. Mirrors the
/// `runOrTrap` single-boundary error handling of the other stores.
@Observable
final class MetricStatsStore {
    let metric: MetricID
    private(set) var points: [MetricPoint] = []
    private(set) var isLoading = false
    private(set) var lastError: String?
    var range: MetricRange = .week
    /// The range `points` belong to: `range` once its read is in, the one
    /// before until then (#918). The chart and its summary read this one.
    private(set) var shownRange: MetricRange = .week

    /// Error captured by `runOrTrap` during the current pass. Published into
    /// `lastError` only at the end of `load()` so a transient failure doesn't
    /// outlive its pass (same pattern as `TodayStore.passError`).
    @ObservationIgnored private var passError: String?
    /// Each range's last read (#918): going back to a range shows it at once,
    /// and the read that follows only refreshes it.
    @ObservationIgnored private var cache: [MetricRange: [MetricPoint]] = [:]

    @ObservationIgnored
    @Dependency(\.healthMetrics) private var healthMetrics
    @ObservationIgnored
    @Dependency(\.date) private var date

    init(metric: MetricID) {
        self.metric = metric
    }

    /// The range's series. Until it arrives, the chart keeps what it showed —
    /// this range's last read, or the previous range's (#918) — so changing
    /// range never puts a loading indicator in its place.
    func load() async {
        let requested = range
        if let cached = cache[requested] {
            points = cached
            shownRange = requested
        }
        isLoading = true
        defer { isLoading = false }
        let loaded: [MetricPoint]?
        switch requested {
        case .today:
            loaded = await runOrTrap { try await healthMetrics.hourlyToday(metric) }
        case .week, .month, .year:
            let today = date.now
            let period = requested.period ?? .week
            let start = period.start(containing: today)
            loaded = await runOrTrap { try await healthMetrics.metricSeries(metric, period.daysSoFar(at: today)) }?
                .filter { $0.date >= start }
        }
        // A range left meanwhile keeps its read for later, without showing it.
        if let loaded { cache[requested] = loaded }
        guard requested == range else { return }
        points = loaded ?? []
        shownRange = requested
        lastError = passError
        passError = nil
    }

    /// Whether there is a chart to keep on screen while a range is read.
    var hasChart: Bool { !points.isEmpty }

    // MARK: - Summary (pure, derived from `points`)

    /// Sum across all buckets — today's total, or the week/month total.
    var total: Double { points.reduce(0) { $0 + $1.value } }

    /// Mean per non-empty bucket (per active hour today, per logged day else).
    var average: Double {
        let active = points.filter { $0.value > 0 }
        guard !active.isEmpty else { return 0 }
        return total / Double(active.count)
    }

    /// Best single bucket (best hour today, best day otherwise).
    var best: Double { points.map(\.value).max() ?? 0 }

    var isEmpty: Bool { points.allSatisfy { $0.value == 0 } }

    private func runOrTrap<T: Sendable>(_ body: () async throws -> T) async -> T? {
        do {
            return try await body()
        } catch {
            passError = error.localizedDescription
            return nil
        }
    }
}
