import Dependencies
import FouleeDomain
import Foundation

/// Santé's measures — steps, active minutes, distance, calories today, hour
/// by hour and day by day, and the weight the iPhone's calorie estimate
/// starts from — plus the access the app asks for and the watch behind the
/// data. One of the three Santé clients,
/// beside `HealthWorkoutsClient` and `HealthWaterClient`.
///
/// All entry points are `async`; callers propagate or trap once at the highest
/// sensible boundary (`TodayStore.refresh()`). The struct-of-closures shape
/// (Point-Free convention) lets previews and tests swap in deterministic stubs
/// without subclassing or mocking.
nonisolated struct HealthMetricsClient: Sendable {
    /// Prompts the user with the system HealthKit sheet on first call, for
    /// every type the app reads and writes (`LiveHealthStore`). Returns `true`
    /// once permissions have been requested (even if denied — the system never
    /// tells us per-type denial, by design).
    var requestAuthorization: @Sendable () async throws -> Bool

    /// The onboarding's one Santé sheet (#1314): what `requestAuthorization`
    /// asks, plus the weight `latestBodyMassKg` would otherwise ask for at the
    /// first iPhone outing, so no Santé sheet waits for the moment of leaving.
    var requestSetupAuthorization: @Sendable () async throws -> Bool
        = { false }

    /// Whether `requestSetupAuthorization` would show its sheet: `false` once
    /// every type was put to the user, which survives « Réinitialiser ».
    /// Defaulted to `true`, a request that turns out unnecessary shows nothing.
    var needsSetupAuthorization: @Sendable () async throws -> Bool
        = { true }

    /// Asks to read the distance of `sports` when it is not the walk's and
    /// run's (#757): a ride's, a swim's, a day on the slopes'. The first
    /// workout of such a sport is the moment, not the first launch. Answers
    /// whether a sheet was shown, so a caller can read again behind it.
    var requestSportAuthorization: @Sendable (_ sports: Set<SportID>) async throws -> Bool
        = { _ in false }

    /// Sum of pas + distance + minutes + active kcal between midnight today
    /// and now, in the user's current calendar.
    var todayMetrics: @Sendable () async throws -> HealthMetrics

    /// Active minutes per calendar day for the last `daysBack` days,
    /// including today. Returns entries from oldest to newest with `0`
    /// minutes for days that had no exercise (so charts/streaks see gaps).
    var dailyMinutes: @Sendable (_ daysBack: Int) async throws -> [DailyMinutes]

    /// The first day Santé lets Foulée read the streak's minutes and workouts
    /// from, when the user opened only part of their history (#1055, iOS 27);
    /// `nil` with the whole of it, before iOS 27, or when Santé does not say.
    var historyStart: @Sendable () async -> Date? = { nil }

    /// Daily totals of `metric` for the last `daysBack` days (today
    /// included), oldest → newest and zero-filled. Values are already in the
    /// metric's display unit (steps, minutes, km, kcal). Drives the per-metric
    /// stats charts for the Week/Month ranges. Defaults to empty so test stubs
    /// that don't care about it compile unchanged.
    var metricSeries: @Sendable (_ metric: MetricID, _ daysBack: Int) async throws -> [MetricPoint]
        = { _, _ in [] }

    /// Hourly totals of `metric` for today (00:00 → now), one point per hour.
    /// Drives the "Aujourd'hui" curve.
    var hourlyToday: @Sendable (_ metric: MetricID) async throws -> [MetricPoint]
        = { _ in [] }

    /// The latest weight recorded in Santé, in kilograms, asking to read it
    /// the first time (#1030). `nil` when refused or never recorded: the
    /// calorie estimate then keeps its 70 kg. Defaulted to `nil`.
    var latestBodyMassKg: @Sendable () async -> Double?
        = { nil }

    /// Emits whenever the user's step/distance/exercise/energy data changes, so
    /// the Today dashboard can refresh live as steps accumulate — no need to
    /// reopen the app or start a walk. Defaults to a stream that never fires.
    var observeChanges: @Sendable () -> AsyncStream<Void>
        = { AsyncStream { $0.finish() } }

    /// Soft detection of the watch behind the user's Health data (issue #185):
    /// is a Garmin source writing into Santé, is there any Apple Watch data,
    /// and when did Garmin last push something today. Never throws — a missing
    /// verdict just means "nothing detected", which keeps every adapted hint
    /// off. Defaulted so stubs that don't care compile unchanged.
    var garminStatus: @Sendable () async -> GarminStatus
        = { GarminStatus() }

    /// Ask iOS to wake the app (hourly, the finest steps cadence allowed) when
    /// new Health samples land, so the widget snapshot stays fresh without the
    /// app being opened. Defaulted to a no-op.
    var enableBackgroundDelivery: @Sendable () async -> Void
        = {}
}

nonisolated extension HealthMetricsClient: DependencyKey {
    /// Stub used in `#Preview`. `liveValue` is supplied in
    /// `HealthMetricsClient+Live.swift` so this file stays HealthKit-free.
    static let previewValue = HealthMetricsClient(
        requestAuthorization: { true },
        todayMetrics: {
            HealthMetrics(steps: 4_218, distanceKm: 1.8, activeMinutes: 24, activeCalories: 142)
        },
        dailyMinutes: { daysBack in previewDailyMinutes(daysBack: daysBack) },
        metricSeries: { metric, daysBack in previewMetricSeries(metric: metric, daysBack: daysBack) },
        hourlyToday: { metric in previewHourlyToday(metric: metric) }
    )

    static let testValue = HealthMetricsClient(
        requestAuthorization: { false },
        todayMetrics: { .zero },
        dailyMinutes: { _ in [] },
        metricSeries: { _, _ in [] },
        hourlyToday: { _ in [] }
    )

    /// Deterministic per-metric daily history for `#Preview`s — mild variation
    /// per day, no randomness.
    private static func previewMetricSeries(metric: MetricID, daysBack: Int) -> [MetricPoint] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return (0..<daysBack).reversed().map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            let wave = Double((offset * 7) % 5) // 0…4
            let value: Double = switch metric {
            case .steps: 4_500 + wave * 380
            case .minutes: 20 + wave * 2
            case .distance: 3.2 + wave * 0.3
            case .calories: 120 + wave * 18
            }
            return MetricPoint(date: date, value: value)
        }
    }

    /// Deterministic hourly curve for `#Preview`s — activity concentrated
    /// around the midday walk, from 00:00 up to the current hour.
    private static func previewHourlyToday(metric: MetricID) -> [MetricPoint] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: .now)
        let currentHour = calendar.component(.hour, from: .now)
        let peak: Double = switch metric {
        case .steps: 1_800
        case .minutes: 8
        case .distance: 1.4
        case .calories: 55
        }
        return (0...max(currentHour, 0)).map { hour in
            let date = calendar.date(byAdding: .hour, value: hour, to: start) ?? start
            let closeness = max(0, 1 - abs(Double(hour) - 12) / 6) // triangular peak at noon
            return MetricPoint(date: date, value: (peak * closeness).rounded())
        }
    }

    /// Deterministic pseudo-history for `#Preview`s: 12-day current streak,
    /// 18-day historical record, mild noise around the 20 min goal.
    private static func previewDailyMinutes(daysBack: Int) -> [DailyMinutes] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let pattern = [24, 22, 21, 26, 23, 22, 25, 0, 28, 24, 23, 22, 24, 21, 0, 0, 25, 22, 24, 26, 23, 22, 21]
        return (0..<daysBack).reversed().map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            let minutes = pattern[offset % pattern.count]
            return DailyMinutes(date: date, minutes: minutes)
        }
    }
}

nonisolated extension DependencyValues {
    var healthMetrics: HealthMetricsClient {
        get { self[HealthMetricsClient.self] }
        set { self[HealthMetricsClient.self] = newValue }
    }
}
