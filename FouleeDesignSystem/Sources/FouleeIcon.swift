import FouleeDomain
import SwiftUI

/// SF Symbol names used across screens, mapped to the design's icon vocabulary
/// (`walk`, `timer`, `flame`, …). Centralised so a future swap is one-line.
nonisolated public enum FouleeIcon {
    // The activity figures are named by the kit's own types too
    // (`ActivityMode.icon`), so they live in its `ActivityGlyph`, which is
    // Foundation-only, and are re-exported here so screens keep one icon table. The
    // day metrics' symbols come from `MetricID.glyph` the same way (#721).
    //
    // Only the neutral one is re-exported: a screen that knows the mode reads
    // `ActivityMode.icon`, and one that doesn't draws this. Re-exporting `walk`
    // and `run` as well left two properties nobody called, which Periphery
    // rightly failed the build on.
    /// Walk *and* run — used wherever the activity isn't known at that point.
    public static let mixedCardio = ActivityGlyph.mixedCardio
    public static let timer = MetricID.minutes.glyph
    public static let check = "checkmark"
    public static let footsteps = MetricID.steps.glyph
    public static let distance = MetricID.distance.glyph
    public static let climb = "mountain.2.fill"
    /// A ride's speed, power and cadence (#749).
    public static let speed = "speedometer"
    public static let power = "bolt.fill"
    public static let cadence = "arrow.triangle.2.circlepath"
    public static let descent = "arrow.down.right"
    public static let flame = MetricID.calories.glyph
    public static let bell = "bell.fill"
    public static let sun = "sun.max.fill"
    public static let heart = "heart.fill"
    public static let play = "play.fill"
    public static let pause = "pause.fill"
    public static let stop = "stop.fill"
    public static let location = "location.fill"
    public static let sparkle = "sparkles"
    public static let target = "target"
    public static let watch = "applewatch"
    public static let merge = "arrow.triangle.merge"
    public static let separate = "arrow.triangle.branch"
    /// « Autre sport » (#743).
    public static let otherSport = "list.bullet"
    /// A personal record on a lift (#885).
    public static let record = "trophy.fill"
    /// A strength session's exercises, the load it moved, an interval
    /// session's efforts (#902).
    public static let exercises = "list.bullet.rectangle"
    public static let volume = "scalemass.fill"
    public static let repetitions = "repeat"
    /// A count of sessions of any sport (#905).
    public static let sessions = "calendar"
    /// A gym and the empty weight of its machines (#983).
    public static let gym = "building.2.fill"
}
