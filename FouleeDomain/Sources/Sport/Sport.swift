import Foundation

/// A sport Foulée can name, as data rather than as a branch (issue #720).
///
/// The raw values are stored — in preferences, in the watch ↔ iPhone payload,
/// in the Connect IQ messages — so they never change. They are the same
/// strings `SessionActivity` and `RecordedActivity` already persist, which is
/// what lets those two enums hand their vocabulary over to this one without a
/// migration.
///
/// Adding a sport is adding a case and its descriptor below; the
/// `CaseIterable` tests then demand its HealthKit and Garmin answers.
nonisolated public enum SportID: String, CaseIterable, Codable, Sendable {
    case walking
    case running
    /// Recorded since #744; the résumé has listed hikes since #217.
    case hiking
    /// A run on trails (#744). HealthKit has no type for it: Santé records a
    /// run, and Foulée tells it apart by `FouleeWorkoutMetadata.sport`.
    case trailRunning
    /// Indoor sessions without a route or steps (#745): duration, heart rate
    /// and calories only.
    case strength
    case hiit
    case yoga
    /// Indoor machines (#746). A rower and an elliptical go nowhere, like
    /// strength; a treadmill run keeps its steps and its distance, without a
    /// route. HealthKit has no treadmill type: Santé records an indoor run,
    /// and Foulée tells it apart by `FouleeWorkoutMetadata.sport`, as a trail.
    case rowing
    case elliptical
    case indoorRunning
    /// Rides (#749), recorded on the watch: a route, a speed in km/h, and the
    /// power and cadence a Bluetooth sensor sends. An indoor ride is a ride
    /// in Santé, indoors, told apart by Foulée's tag.
    case cycling
    case indoorCycling
    /// Laps of a pool (#751), on the watch: lengths, strokes and a SWOLF.
    case poolSwimming
    /// A swim in a lake or the sea (#752): its route from the GPS, a pace per
    /// 100 m. A swim in Santé, told apart from the pool by Foulée's tag.
    case openWaterSwimming
    /// Swim, bike and run in one session (#754), on the watch: one workout in
    /// Santé, with a swim, a ride, a run and the two transitions inside it.
    case triathlon
    /// Snow sports (#755), on the watch: a speed, the route, and the runs
    /// counted from the barometer on the slopes.
    case downhillSkiing
    case crossCountrySkiing
    case snowboarding

    /// Everything Foulée knows about this sport.
    public var descriptor: SportDescriptor {
        switch self {
        case .walking: .walking
        case .running: .running
        case .hiking: .hiking
        case .trailRunning: .trailRunning
        case .strength: .strength
        case .hiit: .hiit
        case .yoga: .yoga
        case .rowing: .rowing
        case .elliptical: .elliptical
        case .indoorRunning: .indoorRunning
        case .cycling: .cycling
        case .indoorCycling: .indoorCycling
        case .poolSwimming: .poolSwimming
        case .openWaterSwimming: .openWaterSwimming
        case .triathlon: .triathlon
        case .downhillSkiing: .downhillSkiing
        case .crossCountrySkiing: .crossCountrySkiing
        case .snowboarding: .snowboarding
        }
    }

    /// The sport HealthKit stamped on a workout, from
    /// `HKWorkoutActivityType.rawValue`. `nil` for a type Foulée cannot name.
    ///
    /// Two sports can share a type (a trail is a run in Santé): the first in
    /// `allCases` answers, the plain one. `init(healthKitActivityRawValue:tag:)`
    /// reads Foulée's own tag to tell them apart.
    ///
    /// The kit stays free of HealthKit (ADR 0007), so the mapping is kept as
    /// raw values here and read through the one extension
    /// `SportID+HealthKit` in FouleeHealth.
    public init?(healthKitActivityRawValue rawValue: UInt) {
        guard let sport = Self.allCases.first(where: { $0.descriptor.healthKitActivityRawValue == rawValue }) else {
            return nil
        }
        self = sport
    }

    /// The sport of a workout: Foulée's tag (`FouleeWorkoutMetadata.sport`)
    /// when it names a sport of the workout's type, the type alone otherwise —
    /// another app's workout, or one Foulée wrote before #744.
    public init?(healthKitActivityRawValue rawValue: UInt, tag: String?) {
        if let tagged = tag.flatMap(Self.init(rawValue:)),
           tagged.descriptor.healthKitActivityRawValue == rawValue {
            self = tagged
        } else {
            self.init(healthKitActivityRawValue: rawValue)
        }
    }

    /// What a workout of this sport carries so that it reads back as itself
    /// (#744): the sport's raw value, under Foulée's own key.
    public var workoutMetadata: [String: Any] {
        [FouleeWorkoutMetadata.sport: rawValue]
    }
}

/// One sport's configuration: what it is, where it happens, which sensors it
/// uses, how its speed reads, and how HealthKit and Garmin name it.
///
/// Live and summary metrics belong to the metric catalog (#721).
nonisolated public struct SportDescriptor: Sendable {
    /// The broad kind of effort, which decides the session's shape.
    public enum Family: Equatable, Sendable {
        /// Walking, running, hiking: steps, a pace, a route.
        case onFoot
        /// Strength, HIIT, yoga, rower, elliptical: a duration, a heart rate,
        /// calories (#745, #746).
        case training
        /// Rides (#749): a speed rather than a pace, no steps.
        case cycling
        /// Swimming (#751): lengths and strokes, under water.
        case swimming
        /// Several sports in one session (#754): its distance is theirs, added.
        case multisport
        /// Skiing and snowboarding (#755): a speed, and a distance of their own.
        case snow
    }

    /// The devices that record a sport.
    public enum Devices: Equatable, Sendable {
        case phoneAndWatch
        /// A ride indoors: the iPhone has no sensor for it (#750).
        case watchOnly
    }

    /// Where the sport happens, which decides whether GPS is asked for.
    public enum Location: Equatable, Sendable {
        case outdoor
        /// No GPS, and no location permission asked for (#745).
        case indoor
    }

    /// How fast the sport moves, which decides how finely its pace is shown.
    public enum Gait: Equatable, Sendable {
        case walk
        case run
    }

    /// How speed is written for this sport.
    public enum SpeedDisplay: Equatable, Sendable {
        /// Minutes per kilometre, « 6'12" /km ».
        case pace
        /// Kilometres per hour, « 24 km/h »: a ride (#749).
        case speed
        /// Minutes per 100 metres, « 2'05"/100 m »: a swim (#752).
        case per100m
        /// No speed: a session that goes nowhere.
        case none
    }

    /// The record told first when an outing beats several (#742).
    public enum LeadingRecord: Equatable, Sendable {
        /// The longest: a walk or a run is told by its distance.
        case distance
        /// The biggest climb: a hike is told by it.
        case climb
    }

    /// How an outing of this sport stands against the earlier ones (#742):
    /// what the session notification and the Bilan say about it.
    public struct Benchmarks: Equatable, Sendable {
        /// Whether the pace says something about the person. A hike's depends
        /// on the slope more than on the walker, so it is never compared.
        public let comparesPace: Bool
        public let leadingRecord: LeadingRecord

        /// A walk's or a run's: paced, told by its distance. Also the rule
        /// for an activity Foulée cannot name.
        public static let paced = Benchmarks(comparesPace: true, leadingRecord: .distance)
        /// A hike's: told by its climb, its pace left alone.
        public static let climbing = Benchmarks(comparesPace: false, leadingRecord: .climb)
        /// A session that goes nowhere (#745): no pace, and with no distance
        /// its records never fire.
        public static let stationary = Benchmarks(comparesPace: false, leadingRecord: .distance)
        /// A ride's (#749): told by its distance. Its speed is not compared:
        /// the sentences that compare speak in seconds per kilometre.
        public static let ridden = Benchmarks(comparesPace: false, leadingRecord: .distance)
    }

    /// The sensors a session of this sport reads.
    public struct Capabilities: OptionSet, Equatable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        /// A route, from the GPS.
        public static let route = Capabilities(rawValue: 1 << 0)
        /// A distance: from the GPS outdoors, from the accelerometer on a
        /// treadmill (#746), where the builder estimates it without a route.
        public static let distance = Capabilities(rawValue: 1 << 3)
        /// Speed, cadence and power from a bike sensor (#749), when paired.
        public static let cyclingSensors = Capabilities(rawValue: 1 << 4)
        /// Lengths and arm strokes, counted by the watch in a pool (#751).
        public static let swimStrokes = Capabilities(rawValue: 1 << 5)
        /// A pause at each stop, a resume on the move, from GPS speed (#843).
        public static let autoPause = Capabilities(rawValue: 1 << 6)
        /// Runs down the slope, counted from the barometer (#755).
        public static let runs = Capabilities(rawValue: 1 << 7)
        /// Sets and the rests between them, marked on the watch (#876).
        public static let sets = Capabilities(rawValue: 1 << 8)
        /// Steps and cadence, from the pedometer.
        public static let steps = Capabilities(rawValue: 1 << 1)
        /// Climb and descent, from the altimeter.
        public static let elevation = Capabilities(rawValue: 1 << 2)
    }

    public let id: SportID
    public let family: Family
    public let location: Location
    public let capabilities: Capabilities
    public let speedDisplay: SpeedDisplay
    /// `nil` for a sport without a pace.
    public let gait: Gait?
    /// Whether the watch follows a change between walking and running during
    /// the outing, one workout per stretch (#265). A hike or a trail is one
    /// sport from start to finish, whatever the pace on the climbs.
    public let followsGaitChanges: Bool
    /// Whether Foulée records this sport itself, or only reads it from Santé.
    public let isRecordable: Bool
    /// Which devices record it, when it is recordable.
    public var devices: Devices = .phoneAndWatch
    /// Kept as resources and resolved on each read, so a label follows the
    /// app's language instead of the one it had when the table was built.
    let labelResource: LocalizedStringResource
    let sessionTitleResource: LocalizedStringResource?
    /// The SF Symbol drawn next to it, from `ActivityGlyph`.
    public let glyph: String
    /// `HKWorkoutActivityType.rawValue`, the stamp the workout carries in Santé.
    public let healthKitActivityRawValue: UInt
    /// How the Garmin app records this sport (#748), `nil` when it does not.
    public let garmin: GarminSport?
    /// Kilocalories per step for a phone-recorded session, the only energy
    /// figure it will ever have (see `SessionActivity.kcalPerStep`).
    public let kcalPerStep: Double?
    /// Kilocalories per minute, for a sport without steps (#745): the phone's
    /// only energy figure for it. Low on purpose, like the per-step rates.
    public var kcalPerMinute: Double?
    public let benchmarks: Benchmarks
    let nounResource: LocalizedStringResource
    let verbResource: LocalizedStringResource

    /// The pickers' and the résumé's word for it: « Marche ».
    public var label: String { kitText(labelResource) }

    /// The word inside a sentence: « Ta plus longue marche ». Every sport
    /// Foulée names is feminine, which the sentences around it rely on.
    public var noun: String { kitText(nounResource) }

    /// What the person does, inside a sentence: « tu marches 15 s/km plus vite ».
    public var verb: String { kitText(verbResource) }

    /// How a session in progress is named to the person doing it: « Ta marche ».
    /// `nil` for a sport Foulée does not record.
    public var sessionTitle: String? { sessionTitleResource.map { kitText($0) } }
}
