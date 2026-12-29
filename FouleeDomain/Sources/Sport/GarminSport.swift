import Foundation

/// How Connect IQ names a sport: the `Activity.Sport` and `Activity.SubSport`
/// values the Garmin app records a session with, and sends in its version 2
/// messages (#748). The numbers are the FIT profile's, fixed by Garmin.
///
/// `SportDescriptor.garmin` is the one table between the two vocabularies;
/// `source/SportCatalog.mc` in getfoulee/garmin records with the same pairs.
nonisolated public struct GarminSport: Equatable, Hashable, Sendable {
    /// `Activity.Sport`.
    public let sport: Int
    /// `Activity.SubSport`, `generic` when the sport alone says it.
    public let subSport: Int

    public init(sport: Int, subSport: Int = Self.genericSubSport) {
        self.sport = sport
        self.subSport = subSport
    }

    /// `Activity.SUB_SPORT_GENERIC`.
    public static let genericSubSport = 0

    // `Activity.Sport` values Foulée records.
    static let running = 1
    static let fitnessEquipment = 4
    static let swimming = 5
    static let training = 10
    static let walking = 11
    static let rowing = 15
    static let hiking = 17
    static let hiit = 62

    // `Activity.SubSport` values Foulée records.
    static let treadmill = 1
    static let trail = 3
    static let indoorRowing = 14
    static let elliptical = 15
    static let lapSwimming = 17
    static let strengthTraining = 20
    static let yoga = 43
}

nonisolated public extension SportID {
    /// The sport a Connect IQ session names: the exact pair first, then the
    /// sport alone, so a sub-sport Foulée does not record (a run on a track)
    /// reads as its plain sport. `nil` for a sport Foulée cannot name.
    init?(garmin: GarminSport) {
        let named = Self.allCases.filter { $0.descriptor.garmin != nil }
        let exact = named.first { $0.descriptor.garmin == garmin }
        let plain = named.first {
            $0.descriptor.garmin?.sport == garmin.sport && $0.descriptor.garmin?.subSport == GarminSport.genericSubSport
        }
        guard let sport = exact ?? plain else { return nil }
        self = sport
    }
}
