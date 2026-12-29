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
    /// A ride's speed (#749).
    public static let speed = "speedometer"
    public static let descent = "arrow.down.right"
    public static let flame = MetricID.calories.glyph
    /// A streak in danger, not lit for today yet (#758).
    public static let flameOutline = "flame"
    public static let bell = "bell.fill"
    /// Turning the reminders back on.
    public static let bellOutline = "bell"
    public static let heart = "heart.fill"
    public static let play = "play.fill"
    public static let pause = "pause.fill"
    public static let stop = "stop.fill"
    public static let location = "location.fill"
    public static let sparkle = "sparkles"
    public static let target = "target"
    public static let watch = "applewatch"
    /// A heart-rate strap or a foot pod.
    public static let sensor = "sensor.fill"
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

    // The rest of the app's vocabulary (#1071): no symbol is spelled outside
    // this table, so the same gesture keeps the same glyph on every screen.
    public static let add = "plus"
    public static let adjust = "slider.horizontal.3"
    public static let appearance = "circle.lefthalf.filled"
    public static let back = "chevron.left"
    public static let calendarAdd = "calendar.badge.plus"
    public static let chevron = "chevron.right"
    public static let clock = "clock"
    public static let close = "xmark"
    public static let cloud = "cloud.fill"
    public static let copy = "doc.on.doc"
    public static let delete = "trash"
    public static let done = "checkmark.circle.fill"
    public static let down = "arrow.down"
    public static let edit = "pencil"
    public static let external = "arrow.up.right"
    public static let feedback = "exclamationmark.bubble.fill"
    public static let finish = "flag.checkered"
    public static let heartRate = "waveform.path.ecg"
    public static let help = "questionmark.circle.fill"
    public static let history = "clock.arrow.circlepath"
    public static let info = "info.circle.fill"
    public static let locationOff = "location.slash"
    public static let locationOutline = "location"
    /// The screen locked against stray taps (#1326).
    public static let lock = "lock.fill"
    public static let morning = "cup.and.saucer"
    public static let next = "forward.fill"
    public static let night = "moon.zzz"
    public static let noWatch = "applewatch.slash"
    public static let notificationsOff = "bell.slash.fill"
    public static let notificationsOffOutline = "bell.slash"
    public static let phone = "iphone"
    public static let privacy = "hand.raised.fill"
    public static let reset = "arrow.counterclockwise"
    public static let rising = "arrowtriangle.up.fill"
    public static let settingsOutline = "gear"
    public static let share = "square.and.arrow.up"
    /// A photo chosen as the shared picture's background (#1238).
    public static let photo = "photo"
    public static let skip = "forward.end.fill"
    public static let sourceCode = "chevron.left.forwardslash.chevron.right"
    public static let support = "lifepreserver.fill"
    public static let swap = "arrow.left.arrow.right"
    public static let sync = "arrow.triangle.2.circlepath"
    public static let up = "arrow.up"
    public static let warning = "exclamationmark.triangle.fill"
    public static let warningOutline = "exclamationmark.triangle"
    public static let watchFace = "watch.analog"
    public static let water = WaterGlyph.glass
    public static let waterOutline = WaterGlyph.smallGlass

    /// The streak's glyph: a flame, hollow on an evening it is in danger (not
    /// lit for today yet), the pause's while one freezes it (#753).
    public static func streak(_ entry: StreakEntry) -> String {
        if entry.isPaused { return pause }
        return entry.isAtRisk ? flameOutline : flame
    }
}
