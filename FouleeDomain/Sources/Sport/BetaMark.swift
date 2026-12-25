import Foundation

/// What Foulée ships without its owner having tried it in the field (#1606):
/// the water, the snow, the triathlon, and the Garmin companion. They stay
/// in the app, marked « Bêta » where they are chosen.
nonisolated public enum BetaMark {
    /// The badge's word, and what VoiceOver adds after the name.
    public static var label: String { kitText("Bêta") }

    /// `name` as VoiceOver reads it beside the badge: « Triathlon, bêta ».
    public static func spoken(_ name: String) -> String {
        kitText("\(name), bêta")
    }
}

nonisolated extension SportID {
    /// Whether the pickers mark this sport « Bêta ».
    public var isBeta: Bool {
        switch self {
        case .poolSwimming, .openWaterSwimming, .triathlon, .downhillSkiing, .crossCountrySkiing, .snowboarding: true
        case .walking, .running, .hiking, .trailRunning, .strength, .hiit, .yoga, .rowing, .elliptical, .indoorRunning,
             .cycling, .indoorCycling: false
        }
    }
}
