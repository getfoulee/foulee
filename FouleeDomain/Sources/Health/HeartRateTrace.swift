import Foundation

/// One heart-rate reading of the live curve (#1178).
nonisolated public struct HeartRateReading: Equatable, Sendable {
    public var date: Date
    public var bpm: Int

    public init(date: Date, bpm: Int) {
        self.date = date
        self.bpm = bpm
    }

    /// How old the sensor's last reading may be and still be shown: 30 s.
    /// During a session the watch measures every five seconds or so, so six
    /// readings in a row are missing by then: a sensor off the skin, not a
    /// loose strap, whose gaps last ten to twenty seconds.
    public static let maximumAge: TimeInterval = 30

    /// The rate while the reading is recent enough to be the wearer's;
    /// `nil` once it is older than `maximumAge`.
    public func bpm(at now: Date) -> Int? {
        now.timeIntervalSince(date) <= Self.maximumAge ? bpm : nil
    }
}

/// The heart rate of the last three minutes, for the watch's curve (#1178):
/// one reading every `spacing` at most, about thirty in all, kept only while
/// the session runs.
nonisolated public struct HeartRateTrace: Equatable, Sendable {
    public static let window: TimeInterval = 180
    public static let spacing: TimeInterval = 6

    public private(set) var readings: [HeartRateReading] = []

    public init() {}

    /// Keeps `bpm` read at `date` when `spacing` has passed since the last
    /// reading kept, and forgets what is older than `window`.
    public mutating func record(_ bpm: Int, at date: Date) {
        if let last = readings.last, date.timeIntervalSince(last.date) < Self.spacing { return }
        readings.append(HeartRateReading(date: date, bpm: bpm))
        readings.removeAll { date.timeIntervalSince($0.date) > Self.window }
    }
}

nonisolated public extension HeartRateZones.Zone {
    /// The zone `bpm` falls in among `zones`, by their bounds; `nil` outside
    /// them all.
    static func containing(_ bpm: Int, in zones: [Self]) -> Self? {
        zones.first { zone in
            (zone.lowerBPM.map { bpm >= $0 } ?? true) && (zone.upperBPM.map { bpm < $0 } ?? true)
        }
    }
}
