import FouleeDomain
import SwiftUI

nonisolated extension SessionActivity {
    /// This activity's colour, from the table both devices draw with (#318,
    /// #320, #334): an outing must not change colours between the wrist, the
    /// mirrored map and the detail screen.
    public var tint: Color {
        switch self {
        case .walking: ActivityPalette.walk
        // A trail or a treadmill run is a run, and never sits beside a road
        // run in one outing.
        case .running, .trailRunning, .indoorRunning: ActivityPalette.run
        case .hiking: ActivityPalette.hike
        // A triathlon is mostly ridden (#754).
        case .cycling, .indoorCycling, .triathlon: ActivityPalette.ride
        case .poolSwimming, .openWaterSwimming: ActivityPalette.swim
        case .strength, .hiit, .yoga, .rowing, .elliptical: ActivityPalette.training
        case .downhillSkiing, .crossCountrySkiing, .snowboarding: ActivityPalette.snow
        }
    }

    /// The same colour on small text — the sport's name over a live outing
    /// (#1337): deeper in light mode, where the walk's cyan, the run's orange
    /// and the hike's green fall under the 4.5:1 text needs.
    public var labelTint: Color {
        switch self {
        case .walking, .downhillSkiing, .crossCountrySkiing, .snowboarding: ReadablePalette.cyanText
        case .running, .trailRunning, .indoorRunning: ReadablePalette.orangeText
        case .hiking: ReadablePalette.greenText
        default: tint
        }
    }
}
