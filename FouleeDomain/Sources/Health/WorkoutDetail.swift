import Foundation

/// Everything we surface for a single workout when the user taps a row
/// in the 7-day résumé. `WorkoutSummary` carries the row-level fields;
/// `heartRateSamples` and `stepsCount` are the extra signals we pull
/// from HealthKit on demand.
nonisolated public struct WorkoutDetail: Equatable, Sendable {
    public var summary: WorkoutSummary
    public var heartRateSamples: [HeartRateSample]
    public var stepsCount: Int
    /// The outing's route, one segment per leg that has one (#319). Empty when
    /// nothing was recorded or Foulée may not read it — the detail then has no
    /// map. Defaulted so existing initialisers compile.
    public var route: [RouteSegment] = []
    /// The time in each heart-rate zone (#1056), `nil` before iOS 27 or when
    /// HealthKit computed none.
    public var heartRateZones: HeartRateZones?

    /// What measured most of the heart rate (#1219): the device with the
    /// most readings, the first one met on a tie. `nil` when Santé named
    /// none.
    public var heartRateDevice: String? {
        var counts: [String: Int] = [:]
        var order: [String] = []
        for device in heartRateSamples.compactMap(\.device) {
            if counts[device] == nil { order.append(device) }
            counts[device, default: 0] += 1
        }
        return order.max { counts[$0, default: 0] < counts[$1, default: 0] }
    }

    /// The top speed along the route (#904), `nil` without one.
    public var maxSpeedKmh: Double? {
        route.compactMap(\.maxSpeedKmh).max()
    }

    public var averageHeartRate: Int? {
        guard !heartRateSamples.isEmpty else { return nil }
        let total = heartRateSamples.reduce(0) { $0 + $1.bpm }
        return total / heartRateSamples.count
    }

    public var maxHeartRate: Int? {
        heartRateSamples.map(\.bpm).max()
    }

    /// The reading closest to `date`, for the finger on the curve (#319).
    /// Samples arrive sorted by date, so a binary search finds it.
    public func heartRate(nearest date: Date) -> HeartRateSample? {
        let samples = heartRateSamples
        guard !samples.isEmpty else { return nil }
        var low = 0
        var high = samples.count - 1
        while low < high {
            let mid = (low + high) / 2
            if samples[mid].date < date { low = mid + 1 } else { high = mid }
        }
        guard low > 0 else { return samples[low] }
        let before = samples[low - 1]
        let after = samples[low]
        return date.timeIntervalSince(before.date) <= after.date.timeIntervalSince(date) ? before : after
    }

    public var minHeartRate: Int? {
        heartRateSamples.map(\.bpm).min()
    }

    public init(
        summary: WorkoutSummary,
        heartRateSamples: [HeartRateSample],
        stepsCount: Int,
        route: [RouteSegment] = [],
        heartRateZones: HeartRateZones? = nil
    ) {
        self.summary = summary
        self.heartRateSamples = heartRateSamples
        self.stepsCount = stepsCount
        self.route = route
        self.heartRateZones = heartRateZones
    }
}

/// Single heart-rate reading during a workout.
nonisolated public struct HeartRateSample: Equatable, Sendable, Identifiable {
    public var id: UUID
    public var date: Date
    public var bpm: Int
    /// What measured it, as Santé names it (#1219): « Apple Watch », a strap,
    /// an armband. `nil` when Santé does not say.
    public var device: String?

    public init(
        id: UUID,
        date: Date,
        bpm: Int,
        device: String? = nil
    ) {
        self.id = id
        self.date = date
        self.bpm = bpm
        self.device = device
    }
}
