import Foundation

/// Every sport Foulée knows, one descriptor each (#1074): the catalogue the
/// `SportID` cases read from, apart from the types so a new sport adds lines
/// here only.
nonisolated extension SportDescriptor {
    static let walking = SportDescriptor(
        id: .walking,
        family: .onFoot,
        location: .outdoor,
        capabilities: [.route, .distance, .steps, .elevation],
        speedDisplay: .pace,
        gait: .walk,
        followsGaitChanges: true,
        isRecordable: true,
        labelResource: "Marche",
        sessionTitleResource: "Ta marche",
        glyph: ActivityGlyph.walk,
        healthKitActivityRawValue: 52,
        garmin: GarminSport(sport: GarminSport.walking),
        kcalPerStep: 0.04,
        benchmarks: .paced,
        nounResource: "marche",
        verbResource: "tu marches"
    )

    static let running = SportDescriptor(
        id: .running,
        family: .onFoot,
        location: .outdoor,
        capabilities: [.route, .distance, .steps, .elevation],
        speedDisplay: .pace,
        gait: .run,
        followsGaitChanges: true,
        isRecordable: true,
        labelResource: "Course",
        sessionTitleResource: "Ta course",
        glyph: ActivityGlyph.run,
        healthKitActivityRawValue: 37,
        garmin: GarminSport(sport: GarminSport.running),
        kcalPerStep: 0.09,
        benchmarks: .paced,
        nounResource: "course",
        verbResource: "tu cours"
    )

    static let hiking = SportDescriptor(
        id: .hiking,
        family: .onFoot,
        location: .outdoor,
        capabilities: [.route, .distance, .steps, .elevation],
        speedDisplay: .pace,
        gait: .walk,
        followsGaitChanges: false,
        isRecordable: true,
        labelResource: "Randonnée",
        sessionTitleResource: "Ta randonnée",
        glyph: ActivityGlyph.hike,
        healthKitActivityRawValue: 24,
        garmin: GarminSport(sport: GarminSport.hiking),
        // Walking's: the climb costs more, but the phone has no honest figure
        // for it, and under-crediting is the rule (`ActivitySegmentation`).
        kcalPerStep: 0.04,
        benchmarks: .climbing,
        nounResource: "randonnée",
        verbResource: "tu marches"
    )

    static let trailRunning = SportDescriptor(
        id: .trailRunning,
        family: .onFoot,
        location: .outdoor,
        capabilities: [.route, .distance, .steps, .elevation],
        speedDisplay: .pace,
        gait: .run,
        followsGaitChanges: false,
        isRecordable: true,
        labelResource: "Trail",
        sessionTitleResource: "Ton trail",
        glyph: ActivityGlyph.trail,
        // A run in Santé: HealthKit has no trail type. Foulée's tag tells it
        // apart (`SportID.workoutMetadata`).
        healthKitActivityRawValue: 37,
        garmin: GarminSport(sport: GarminSport.running, subSport: GarminSport.trail),
        kcalPerStep: 0.09,
        // Its pace depends on the slope, like a hike's.
        benchmarks: .climbing,
        // « Ta plus longue course en trail »: the sentences around the noun
        // are written for a feminine word.
        nounResource: "course en trail",
        verbResource: "tu cours"
    )

    // Indoor sessions (#745): no route, no steps, no climb, so no GPS and no
    // location permission. The watch measures their heart rate and energy;
    // the phone estimates the energy from the duration, at low rates (MET 2.5
    // to 8 for about 70 kg, rounded down): under-crediting is the rule for an
    // estimate.

    static let strength = SportDescriptor(
        id: .strength,
        family: .training,
        location: .indoor,
        capabilities: [.sets],
        speedDisplay: .none,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        labelResource: "Renfo",
        sessionTitleResource: "Ta séance de renfo",
        glyph: ActivityGlyph.strength,
        healthKitActivityRawValue: 50,
        garmin: GarminSport(sport: GarminSport.training, subSport: GarminSport.strengthTraining),
        kcalPerStep: nil,
        kcalPerMinute: 4,
        benchmarks: .stationary,
        nounResource: "séance de renfo",
        verbResource: "tu t'entraînes"
    )

    static let hiit = SportDescriptor(
        id: .hiit,
        family: .training,
        location: .indoor,
        capabilities: [],
        speedDisplay: .none,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        labelResource: "HIIT",
        sessionTitleResource: "Ta séance de HIIT",
        glyph: ActivityGlyph.hiit,
        healthKitActivityRawValue: 63,
        garmin: GarminSport(sport: GarminSport.hiit),
        kcalPerStep: nil,
        kcalPerMinute: 8,
        benchmarks: .stationary,
        nounResource: "séance de HIIT",
        verbResource: "tu t'entraînes"
    )

    static let yoga = SportDescriptor(
        id: .yoga,
        family: .training,
        location: .indoor,
        capabilities: [],
        speedDisplay: .none,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        labelResource: "Yoga",
        sessionTitleResource: "Ta séance de yoga",
        glyph: ActivityGlyph.yoga,
        healthKitActivityRawValue: 57,
        garmin: GarminSport(sport: GarminSport.training, subSport: GarminSport.yoga),
        kcalPerStep: nil,
        kcalPerMinute: 3,
        benchmarks: .stationary,
        nounResource: "séance de yoga",
        verbResource: "tu t'entraînes"
    )

    // Indoor machines (#746). The rower and the elliptical are priced by the
    // minute like strength (MET 5 to 7 for about 70 kg, rounded down). The
    // Apple Watch measures no distance on either without a connected machine,
    // so they show none: no « 0,00 km ».

    static let rowing = SportDescriptor(
        id: .rowing,
        family: .training,
        location: .indoor,
        capabilities: [],
        speedDisplay: .none,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        labelResource: "Rameur",
        sessionTitleResource: "Ta séance de rameur",
        glyph: ActivityGlyph.rower,
        healthKitActivityRawValue: 35,
        garmin: GarminSport(sport: GarminSport.rowing, subSport: GarminSport.indoorRowing),
        kcalPerStep: nil,
        kcalPerMinute: 6,
        benchmarks: .stationary,
        nounResource: "séance de rameur",
        verbResource: "tu rames"
    )

    static let elliptical = SportDescriptor(
        id: .elliptical,
        family: .training,
        location: .indoor,
        capabilities: [],
        speedDisplay: .none,
        gait: nil,
        followsGaitChanges: false,
        isRecordable: true,
        labelResource: "Elliptique",
        sessionTitleResource: "Ta séance d'elliptique",
        glyph: ActivityGlyph.elliptical,
        healthKitActivityRawValue: 16,
        garmin: GarminSport(sport: GarminSport.fitnessEquipment, subSport: GarminSport.elliptical),
        kcalPerStep: nil,
        kcalPerMinute: 5,
        benchmarks: .stationary,
        nounResource: "séance d'elliptique",
        verbResource: "tu t'entraînes"
    )

    /// A run on a treadmill: steps, the distance the watch estimates from
    /// them, a pace; no route, no climb, so no GPS.
    static let indoorRunning = SportDescriptor(
        id: .indoorRunning,
        family: .onFoot,
        location: .indoor,
        capabilities: [.distance, .steps],
        speedDisplay: .pace,
        gait: .run,
        // One sport from start to finish: a walk on the belt is still the
        // treadmill session the person started.
        followsGaitChanges: false,
        isRecordable: true,
        labelResource: "Tapis",
        sessionTitleResource: "Ta course sur tapis",
        glyph: ActivityGlyph.treadmill,
        // A run in Santé, indoors: HealthKit has no treadmill type. Foulée's
        // tag tells it apart (`SportID.workoutMetadata`).
        healthKitActivityRawValue: 37,
        garmin: GarminSport(sport: GarminSport.running, subSport: GarminSport.treadmill),
        kcalPerStep: 0.09,
        benchmarks: .paced,
        nounResource: "course sur tapis",
        verbResource: "tu cours"
    )
}
