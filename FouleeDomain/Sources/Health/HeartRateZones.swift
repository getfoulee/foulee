import Foundation

/// The time a session spent in each heart-rate zone (#1056), as HealthKit
/// computes it for a workout written by a builder (iOS 27). Read from
/// `HKWorkout`, drawn under the heart-rate curve of the detail.
nonisolated public struct HeartRateZones: Equatable, Sendable {
    public struct Zone: Equatable, Sendable, Identifiable {
        /// 1 for the lowest zone.
        public var number: Int
        /// `nil` for the lowest zone, which has no floor.
        public var lowerBPM: Int?
        /// `nil` for the highest zone, which has no ceiling.
        public var upperBPM: Int?
        public var seconds: TimeInterval

        public var id: Int { number }

        public init(number: Int, lowerBPM: Int?, upperBPM: Int?, seconds: TimeInterval) {
            self.number = number
            self.lowerBPM = lowerBPM
            self.upperBPM = upperBPM
            self.seconds = seconds
        }

        /// « Zone 2 ».
        public func title(locale: Locale = .app) -> String {
            kitText("Zone \(number)", locale: locale)
        }

        /// « 120-140 bpm », « < 120 bpm », « > 170 bpm ».
        public func rangeText(locale: Locale = .app) -> String {
            switch (lowerBPM, upperBPM) {
            case let (low?, high?): kitText("\(low)-\(high) bpm", locale: locale)
            case let (nil, high?): kitText("< \(high) bpm", locale: locale)
            case let (low?, nil): kitText("> \(low) bpm", locale: locale)
            case (nil, nil): ""
            }
        }

        /// « Zone 2, de 120 à 140 battements par minute, 12 minutes » for
        /// VoiceOver, which reads « bpm » letter by letter.
        public func spokenText(locale: Locale = .app) -> String {
            let time = spokenDurationText(seconds: seconds, locale: locale)
            return switch (lowerBPM, upperBPM) {
            case let (low?, high?): kitText("Zone \(number), de \(low) à \(high) battements par minute, \(time)", locale: locale)
            case let (nil, high?): kitText("Zone \(number), sous \(high) battements par minute, \(time)", locale: locale)
            case let (low?, nil): kitText("Zone \(number), au-dessus de \(low) battements par minute, \(time)", locale: locale)
            case (nil, nil): kitText("Zone \(number), \(time)", locale: locale)
            }
        }
    }

    /// Lowest zone first.
    public let zones: [Zone]

    /// `nil` when no time was spent in any zone: nothing to draw.
    public init?(zones: [Zone]) {
        guard zones.contains(where: { $0.seconds > 0 }) else { return nil }
        self.zones = zones.sorted { $0.number < $1.number }
    }

    public var totalSeconds: TimeInterval { zones.reduce(0) { $0 + $1.seconds } }

    /// The zone's part of the time in zones, 0…1.
    public func share(of zone: Zone) -> Double {
        totalSeconds > 0 ? zone.seconds / totalSeconds : 0
    }
}

// MARK: - Live zone (#1057)

public extension HeartRateZones {
    /// The zone's number, 1 for the lowest, from HealthKit's `index` among
    /// those of its configuration: the indices need not start at 1.
    static func number(ofIndex index: Int, among indices: [Int]) -> Int? {
        indices.sorted().firstIndex(of: index).map { $0 + 1 }
    }

    /// « bpm · Z2 », under the live heart rate; « bpm » before a zone.
    static func liveUnitText(zone: Int?, locale: Locale = .app) -> String {
        guard let zone else { return "bpm" }
        return kitText("bpm · Z\(zone)", locale: locale)
    }
}

nonisolated public extension WatchWorkoutMetrics {
    /// The live heart rate for VoiceOver, with who measures it when it is not
    /// the wrist (#1220): the word for the little sensor beside the figure.
    var spokenHeartRate: String {
        let rate = spokenHeartRateText(heartRate, zone: heartRateZone)
        return heartRateIsExternal ? kitText("\(rate), mesurés par un capteur") : rate
    }
}

/// « 142 battements par minute, zone 2 » for VoiceOver; the zone left out
/// before HealthKit states one.
nonisolated public func spokenHeartRateText(_ beatsPerMinute: Int?, zone: Int?, locale: Locale = .app) -> String {
    let rate = spokenHeartRateText(beatsPerMinute, locale: locale)
    guard let zone, beatsPerMinute != nil else { return rate }
    return kitText("\(rate), zone \(zone)", locale: locale)
}
