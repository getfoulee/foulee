import FouleeDomain
import HealthKit

/// The latest weight in Santé, for the iPhone's calorie estimate (#1030).
///
/// Asked with the onboarding's Santé sheet (#1314), not with the launch
/// permissions: a refusal costs only a closer estimate, which then keeps its
/// 70 kg. An install that went through the onboarding before #1314 is asked
/// here, before its first iPhone session's clock starts. HealthKit hides a
/// refused read, so refused and never recorded both come back as `nil`.
nonisolated func latestBodyMass(store: HKHealthStore) async -> Double? {
    guard HKHealthStore.isHealthDataAvailable() else { return nil }
    let type = HKQuantityType(.bodyMass)
    let status = await FouleeLog.session.fallback("statut poids") {
        try await store.statusForAuthorizationRequest(toShare: [], read: [type])
    }
    if status == .shouldRequest {
        _ = await FouleeLog.session.fallback("autorisation poids") {
            try await store.requestAuthorization(toShare: [], read: [type])
        }
    }
    let latest = HKSampleQueryDescriptor(
        predicates: [.quantitySample(type: type)],
        sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
        limit: 1
    )
    let samples = await FouleeLog.session.fallback("lecture poids") { try await latest.result(for: store) }
    return samples?.first?.quantity.doubleValue(for: .gramUnit(with: .kilo))
}
