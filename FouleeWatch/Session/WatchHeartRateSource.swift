import FouleeDomain
import FouleeHealth
import Foundation
import HealthKit

/// Who measures the heart rate of the session (#1220): the wrist, or a strap
/// or an armband paired with the watch, which watchOS prefers by itself.
///
/// The builder gives the value without its device; Santé's sample names it.
/// Asked once a minute at most, as a sensor may be put on, or run flat, on
/// the way.
struct WatchHeartRateSource {
    static let interval: TimeInterval = 60

    /// Whether the newest reading since a date comes from another device than
    /// the watch; `nil` when Santé cannot say.
    var isExternal: @Sendable (_ start: Date) async -> Bool? = Self.newestIsExternal

    /// The last answer.
    private(set) var isSensor = false
    private var askedAt: Date?

    /// Whether to ask at `now`; answers `true` once a minute.
    mutating func takeDue(at now: Date) -> Bool {
        if let askedAt, now.timeIntervalSince(askedAt) < Self.interval { return false }
        askedAt = now
        return true
    }

    /// Keeps the last answer when there is none.
    mutating func answer(_ isExternal: Bool?) {
        isSensor = isExternal ?? isSensor
    }

    /// A new outing: nothing is known of its sensor yet.
    mutating func forget() {
        (isSensor, askedAt) = (false, nil)
    }

    nonisolated private static let store = HKHealthStore()

    nonisolated private static func newestIsExternal(since start: Date) async -> Bool? {
        let newest = await FouleeLog.session.fallback("capteur de fréquence cardiaque") {
            try await HKSampleQueryDescriptor(
                predicates: [.quantitySample(
                    type: HKQuantityType(.heartRate),
                    predicate: HKQuery.predicateForSamples(withStart: start, end: nil, options: .strictStartDate)
                )],
                sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)],
                limit: 1
            ).result(for: store).first
        }
        return newest.flatMap(\.self)?.device.map { !$0.isAppleWatch }
    }
}
