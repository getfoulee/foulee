import Foundation

nonisolated extension SportDescriptor {
    // Rides (#749). The watch measures their energy and reads a bike sensor;
    // the iPhone records an outdoor ride with the GPS alone (#750), its
    // distance summed along the route, and estimates the energy by the minute
    // (MET 6 for about 70 kg, rounded down).

    static let cycling = SportDescriptor(
        id: .cycling,
        family: .cycling,
        location: .outdoor,
        capabilities: [.route, .distance, .elevation, .cyclingSensors, .autoPause],
        speedDisplay: .speed,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        labelResource: "Vélo",
        sessionTitleResource: "Ta sortie à vélo",
        glyph: ActivityGlyph.cycling,
        healthKitActivityRawValue: 13,
        garmin: nil,
        kcalPerStep: nil,
        kcalPerMinute: 6,
        benchmarks: .ridden,
        nounResource: "sortie à vélo",
        verbResource: "tu roules"
    )

    /// A home trainer: no route and no distance of its own, but the speed,
    /// cadence and power a sensor sends. The watch's only: the iPhone would
    /// measure nothing indoors.
    static let indoorCycling = SportDescriptor(
        id: .indoorCycling,
        family: .cycling,
        location: .indoor,
        capabilities: [.cyclingSensors],
        speedDisplay: .speed,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        devices: .watchOnly,
        labelResource: "Vélo d'intérieur",
        sessionTitleResource: "Ta séance de vélo d'intérieur",
        glyph: ActivityGlyph.indoorCycling,
        // A ride in Santé, indoors. Foulée's tag tells it apart.
        healthKitActivityRawValue: 13,
        garmin: nil,
        kcalPerStep: nil,
        kcalPerMinute: 6,
        benchmarks: .stationary,
        nounResource: "séance de vélo d'intérieur",
        verbResource: "tu roules"
    )

    // A pool (#751), on the watch alone: the iPhone stays dry. The Garmin app
    // records it too (#846), with the pool asked before it starts. The watch
    // measures the energy; the per-minute rate is the rule every recordable
    // sport follows (MET 6 for about 70 kg, rounded down).

    static let poolSwimming = SportDescriptor(
        id: .poolSwimming,
        family: .swimming,
        location: .indoor,
        capabilities: [.distance, .swimStrokes],
        speedDisplay: .none,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        devices: .watchOnly,
        labelResource: "Piscine",
        sessionTitleResource: "Ta séance de natation",
        glyph: ActivityGlyph.poolSwim,
        healthKitActivityRawValue: 46,
        garmin: GarminSport(sport: GarminSport.swimming, subSport: GarminSport.lapSwimming),
        kcalPerStep: nil,
        kcalPerMinute: 6,
        benchmarks: .ridden,
        nounResource: "séance de natation",
        verbResource: "tu nages"
    )

    /// Open water (#752): the GPS draws the route between strokes, the watch
    /// counts the strokes and the distance; no pool, no lengths.
    static let openWaterSwimming = SportDescriptor(
        id: .openWaterSwimming,
        family: .swimming,
        location: .outdoor,
        capabilities: [.route, .distance, .swimStrokes],
        speedDisplay: .per100m,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        devices: .watchOnly,
        labelResource: "Eau libre",
        sessionTitleResource: "Ta nage en eau libre",
        glyph: ActivityGlyph.openWaterSwim,
        // A swim in Santé. Foulée's tag tells it apart from a pool.
        healthKitActivityRawValue: 46,
        garmin: nil,
        kcalPerStep: nil,
        kcalPerMinute: 6,
        benchmarks: .ridden,
        nounResource: "nage en eau libre",
        verbResource: "tu nages"
    )

    /// Swim, bike and run in one session (#754): an open-water swim, a ride
    /// and a run, with a timed transition between each. One workout in Santé,
    /// `swimBikeRun`, the disciplines inside it. The watch's only.
    static let triathlon = SportDescriptor(
        id: .triathlon,
        family: .multisport,
        location: .outdoor,
        capabilities: [.route, .distance, .steps, .elevation, .cyclingSensors, .swimStrokes],
        // Each discipline shows its own speed: see `TriathlonStage`.
        speedDisplay: .none,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        devices: .watchOnly,
        labelResource: "Triathlon",
        sessionTitleResource: "Ton triathlon",
        glyph: ActivityGlyph.triathlon,
        healthKitActivityRawValue: 82,
        garmin: nil,
        kcalPerStep: nil,
        kcalPerMinute: 6,
        benchmarks: .ridden,
        nounResource: "séance de triathlon",
        verbResource: "tu enchaînes"
    )

    // The slopes (#755), on the watch alone (owner's choice): a speed in
    // km/h, the route, and the descent the barometer counts. A run down the
    // slope is counted by `SkiRunCounter`; cross-country skiing has none.

    static let downhillSkiing = SportDescriptor(
        id: .downhillSkiing,
        family: .snow,
        location: .outdoor,
        capabilities: [.route, .distance, .elevation, .runs],
        speedDisplay: .speed,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        devices: .watchOnly,
        labelResource: "Ski alpin",
        sessionTitleResource: "Ta sortie à ski",
        glyph: ActivityGlyph.downhillSkiing,
        healthKitActivityRawValue: 61,
        garmin: nil,
        kcalPerStep: nil,
        kcalPerMinute: 6,
        benchmarks: .ridden,
        nounResource: "sortie à ski",
        verbResource: "tu skies"
    )

    static let crossCountrySkiing = SportDescriptor(
        id: .crossCountrySkiing,
        family: .snow,
        location: .outdoor,
        capabilities: [.route, .distance, .elevation],
        speedDisplay: .speed,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        devices: .watchOnly,
        labelResource: "Ski de fond",
        sessionTitleResource: "Ta sortie en ski de fond",
        glyph: ActivityGlyph.crossCountrySkiing,
        healthKitActivityRawValue: 60,
        garmin: nil,
        kcalPerStep: nil,
        kcalPerMinute: 6,
        benchmarks: .ridden,
        nounResource: "sortie en ski de fond",
        verbResource: "tu skies"
    )

    static let snowboarding = SportDescriptor(
        id: .snowboarding,
        family: .snow,
        location: .outdoor,
        capabilities: [.route, .distance, .elevation, .runs],
        speedDisplay: .speed,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        devices: .watchOnly,
        labelResource: "Snowboard",
        sessionTitleResource: "Ta sortie en snowboard",
        glyph: ActivityGlyph.snowboarding,
        healthKitActivityRawValue: 67,
        garmin: nil,
        kcalPerStep: nil,
        kcalPerMinute: 6,
        benchmarks: .ridden,
        nounResource: "sortie en snowboard",
        verbResource: "tu glisses"
    )
}
