import Dependencies
import FouleeDomain
import Foundation

/// Santé's water (`dietaryWater`): the glasses logged, taken back and read
/// back for the hydration card, its screen and the Bilan. One of the three
/// Santé clients, beside `HealthMetricsClient` and `HealthWorkoutsClient`.
///
/// The struct-of-closures shape (Point-Free convention) lets previews and
/// tests swap in deterministic stubs without subclassing or mocking.
nonisolated struct HealthWaterClient: Sendable {
    /// Emits whenever `dietaryWater` changes — including water that synced in
    /// from the paired watch — so the hydration card can refresh live instead
    /// of showing a stale total. Defaults to a stream that never fires.
    var observeWaterChanges: @Sendable () -> AsyncStream<Void>
        = { AsyncStream { $0.finish() } }

    /// Log one drink to Apple Health as a `dietaryWater` sample of
    /// `milliliters`, returning the sample's identifier so the glass can be
    /// taken back (issue #354). Defaulted to a no-op so test stubs compile.
    var logWater: @Sendable (_ milliliters: Int) async throws -> UUID
        = { _ in UUID() }

    /// Log a glass noted elsewhere — « J'ai bu » at the Garmin watch (ADR
    /// 0009, D8) — at the time it was drunk, unless Santé already holds one
    /// with the same `syncIdentifier`: a glass delivered twice counts once.
    /// Defaulted to a no-op.
    var logSyncedWater: @Sendable (_ milliliters: Int, _ date: Date, _ syncIdentifier: String) async throws -> Void
        = { _, _, _ in }

    /// Delete a `dietaryWater` sample this app wrote — the « Annuler » of a
    /// glass (issue #354). HealthKit only lets an app delete its own samples,
    /// so this can never take back water another app logged. Defaulted to a
    /// no-op.
    var deleteWater: @Sendable (_ sample: UUID) async throws -> Void
        = { _ in }

    /// Total `dietaryWater` logged today, in millilitres. Defaulted to 0.
    var todayWaterML: @Sendable () async throws -> Int
        = { 0 }

    /// Whether the user explicitly denied *writing* `dietaryWater`. Read
    /// denial is invisible by design (queries just return zeros), but write
    /// denial is detectable — check it before logging a glass so the failure
    /// can be explained instead of swallowed. Defaulted to `false`.
    var waterWriteDenied: @Sendable () async -> Bool
        = { false }

    /// Today's `dietaryWater` samples, oldest first — the Hydratation screen's
    /// glass-by-glass timeline (issue #355). Defaulted to none.
    var waterToday: @Sendable () async throws -> [WaterSample]
        = { [] }

    /// Daily `dietaryWater` totals in millilitres over the last `daysBack`
    /// days, today included, oldest first and zero-filled (issue #355).
    /// Defaulted to none.
    var waterSeries: @Sendable (_ daysBack: Int) async throws -> [MetricPoint]
        = { _ in [] }
}

nonisolated extension HealthWaterClient: DependencyKey {
    /// Stub used in `#Preview`. `liveValue` is supplied in
    /// `HealthWaterClient+Live.swift` so this file stays HealthKit-free.
    static let previewValue = HealthWaterClient(
        todayWaterML: { 1_000 },
        waterToday: { previewWaterToday() },
        waterSeries: { daysBack in previewWaterSeries(daysBack: daysBack) }
    )

    /// Every closure at its default: no water, nothing written.
    static let testValue = HealthWaterClient()

    /// Four glasses this morning, two writers — the Hydratation screen's
    /// timeline in `#Preview`.
    private static func previewWaterToday() -> [WaterSample] {
        let today = Calendar.current.startOfDay(for: .now)
        return [(8, "Foulée"), (10, "Apple Watch"), (12, "Foulée"), (14, "Foulée")].map { hour, source in
            WaterSample(
                id: UUID(),
                date: today.addingTimeInterval(TimeInterval(hour * 3_600)),
                milliliters: 250,
                sourceName: source,
                isOwn: source == "Foulée"
            )
        }
    }

    /// Deterministic daily water around a 2 L goal.
    private static func previewWaterSeries(daysBack: Int) -> [MetricPoint] {
        let today = Calendar.current.startOfDay(for: .now)
        return (0..<daysBack).reversed().map { offset in
            let date = Calendar.current.date(byAdding: .day, value: -offset, to: today) ?? today
            return MetricPoint(date: date, value: offset == 0 ? 1_000 : Double(1_500 + (offset * 250) % 1_000))
        }
    }
}

nonisolated extension DependencyValues {
    var healthWater: HealthWaterClient {
        get { self[HealthWaterClient.self] }
        set { self[HealthWaterClient.self] = newValue }
    }
}
