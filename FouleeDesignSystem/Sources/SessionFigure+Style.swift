import FouleeDomain
import SwiftUI

extension SessionFigure.Kind {
    /// The symbol drawn beside the figure (#902): the day metrics' own for
    /// the distance, the steps and the calories.
    public var icon: String {
        switch self {
        case .sets: ActivityGlyph.strength
        case .exercises: FouleeIcon.exercises
        case .volume: FouleeIcon.volume
        case .repetitions: FouleeIcon.repetitions
        case .effortTime, .pace, .swimPace: FouleeIcon.timer
        case .bestRepetition: FouleeIcon.record
        case .distance: FouleeIcon.distance
        case .speed, .maxSpeed: FouleeIcon.speed
        case .runs: FouleeIcon.descent
        case .steps: FouleeIcon.footsteps
        case .climb: FouleeIcon.climb
        case .descent: FouleeIcon.descent
        case .calories: FouleeIcon.flame
        }
    }

    /// The colour of its symbol and its label: a text shade, readable on a
    /// light card (#658).
    public var tint: Color {
        switch self {
        case .sets, .exercises, .repetitions, .bestRepetition, .steps: ReadablePalette.purpleText
        case .volume, .pace, .speed, .maxSpeed, .swimPace: ReadablePalette.indigoText
        case .effortTime, .runs, .climb, .descent: ReadablePalette.greenText
        case .distance: ReadablePalette.blueText
        case .calories: ReadablePalette.orangeText
        }
    }
}
