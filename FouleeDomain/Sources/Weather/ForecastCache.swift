import Foundation

/// The forecasts already fetched (#1040), so the home asks WeatherKit at most
/// once per half hour for one place and one hour: every refresh of the home
/// (a Santé update, a return to the foreground, a pull) used to ask again.
///
/// A place is the coordinate rounded to two decimals, about a kilometre: a
/// forecast does not change across a street. An hour is the forecast's hour,
/// the one the home asks about.
nonisolated public struct ForecastCache<Value: Sendable>: Sendable {
    /// How long a forecast is kept.
    public static var lifetime: TimeInterval { 30 * 60 }

    /// The place, in hundredths of a degree, and the hour since 2001.
    private static func key(_ coordinate: Coordinate, _ time: Date) -> [Int] {
        [
            Int((coordinate.latitude * 100).rounded()),
            Int((coordinate.longitude * 100).rounded()),
            Int((time.timeIntervalSinceReferenceDate / 3_600).rounded(.down)),
        ]
    }

    /// `coordinate` to the hundredth of a degree, about a kilometre: the
    /// place a forecast is asked for. No forecast is finer, and the exact
    /// position stays on the device.
    public static func place(_ coordinate: Coordinate) -> Coordinate {
        Coordinate(
            latitude: (coordinate.latitude * 100).rounded() / 100,
            longitude: (coordinate.longitude * 100).rounded() / 100
        )
    }

    private var entries: [[Int]: (fetchedAt: Date, value: Value)] = [:]

    public init() {}

    /// The forecast kept for `coordinate` and `time`, unless it is older
    /// than `lifetime` at `now`.
    public func value(at coordinate: Coordinate, for time: Date, now: Date) -> Value? {
        guard let entry = entries[Self.key(coordinate, time)],
              now.timeIntervalSince(entry.fetchedAt) < Self.lifetime else { return nil }
        return entry.value
    }

    /// Keeps `value` for `coordinate` and `time`, fetched at `now`; the
    /// forecasts gone stale are dropped.
    public mutating func keep(_ value: Value, at coordinate: Coordinate, for time: Date, now: Date) {
        entries = entries.filter { now.timeIntervalSince($0.value.fetchedAt) < Self.lifetime }
        entries[Self.key(coordinate, time)] = (now, value)
    }
}
