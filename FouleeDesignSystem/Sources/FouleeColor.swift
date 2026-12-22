import SwiftUI

/// Brand palette and gradients shared across the app.
///
/// The iPhone, its widgets and its Live Activity draw with the identity of
/// the redesign (#1409): Encre, Piste, Lilas, Soleil and Ivoire, in
/// `FouleeColor+Identity`. The watch keeps the violet it was drawn in
/// (#1405): a token the watch reads keeps its old value there.
public enum FouleeColor {
    /// The steps, the selection, the accent on text: Lilas on the iPhone.
    #if os(watchOS)
    public static let accentMid = Color(hex: 0xBF5AF2)
    #else
    public static let accentMid = lilas
    #endif
    /// A Settings row's icon square, under a white glyph: the deep Lilas,
    /// 5.9:1 with white in every mode.
    public static let accentEnd = Color(hex: 0x6A4BD0)
    public static let accentSecondary = Color(hex: 0x5E5CE6)

    public static let success = ReadablePalette.green
    public static let warning = ReadablePalette.orange
    /// Destroying and failing, never mistaken for Piste: a crimson, 4.5:1
    /// on Ivoire in light mode and on the night in dark mode. The heart rate
    /// takes it too, beside its zones.
    public static let danger = Color.identity(
        light: 0xC01E43,
        dark: 0xFF5C7A,
        lightContrast: 0xA3173A,
        darkContrast: 0xFF8DA1
    )

    /// Water — the hydration card, screen, settings and Bilan block. A token
    /// here rather than on a view: a static on a `View` is main-actor
    /// isolated, and the Réglages page model reads it from a nonisolated
    /// context (issue #405).
    public static let water = Color.teal

    // The system tints the app used spelled out (#1071), kept as they were so
    // nothing changes colour: a gesture keeps its tint on every screen.
    /// The streak's flame, and a reminder that cannot fire.
    public static let flame = Color.orange
    /// A small warning on the wrist, and a failed glass on the iPhone.
    public static let attention = Color.orange
    /// Stopping, and an error said in words.
    public static let stop = Color.red
    /// Resuming a paused session.
    public static let resume = Color.green
    /// A session on pause: Soleil on the iPhone, under `onAction`.
    #if os(watchOS)
    public static let pausing = Color.yellow
    #else
    public static let pausing = soleil
    #endif
    /// Moving on: the next step, the map.
    public static let onward = Color(hex: 0x0A84FF)
    /// The glow under the Bilan's streak.
    public static let streakGlow = Color(hex: 0xFF6B00)
    /// Under white text laid over a sport's illustration (#1412): the dark
    /// end of `SportPanorama`'s gradient. One token so it follows the palette.
    public static let panoramaShade = Color(hex: 0x1A0E2E)
    // The greys (#1339): five steps of the system grey, each for one role, so
    // a track or a rule reads the same on every screen. The grey of text is
    // `secondaryText` on the iPhone, `.secondary` on the watch.
    /// A surface barely there: a day still to come, a thumbnail's backdrop.
    public static let faint = Color.gray.opacity(0.1)
    /// A small control's fill: a chip, a secondary button, a round icon.
    public static let subtleFill = Color.gray.opacity(0.16)
    /// The empty part of a ring or a bar.
    public static let track = Color.gray.opacity(0.18)
    /// A rule between two things: a separator, a chip's outline.
    public static let hairline = Color.gray.opacity(0.25)
    /// A mark left out: a goal not reached, a day off, a step still to come.
    public static let muted = Color.gray.opacity(0.3)
    /// Water, filled: the app's teal, the widgets' too (#1071).
    public static let waterGradient = LinearGradient(
        colors: [water.opacity(0.7), water],
        startPoint: .top,
        endPoint: .bottom
    )

    /// Lilas, filled: the steps' ring, a selected choice. `onAccent` on it.
    public static let accentGradient = LinearGradient(
        colors: [accentMid, lilasDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Piste, behind the main buttons and the selected days, under Encre
    /// (`onAction`, 4.8:1 at least): white on Piste falls to 3:1.
    public static let buttonGradient = LinearGradient(
        colors: [action, actionDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let streakGradient = LinearGradient(
        colors: [
            warning,
            Color.readable(dark: Color(hex: 0xFF6B00), light: 0xC85400, increasedContrast: 0x8F3D00)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// The minutes' ring: Piste, deeper in light mode where Piste itself
    /// falls under the 3:1 a ring needs on Ivoire.
    public static let activityGradient = LinearGradient(
        colors: [minutes, minutesDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// The widgets' background (#725): Encre in every mode, so what sits on
    /// it takes the bright shades (`MetricID.brightTint`).
    public static let nightGradient = LinearGradient(
        colors: [Color(hex: 0x2E1F3E), encre],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// `activityGradient` on `nightGradient`: its dark-mode shades in every mode.
    public static let activityGradientOnNight = LinearGradient(
        colors: [minutesBright, actionDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// `accentGradient` on `nightGradient`: Lilas itself in every mode.
    public static let accentGradientOnNight = LinearGradient(
        colors: [lilasBright, Color(hex: 0xB39BFF)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

extension Color {
    /// Build a color from a 0xRRGGBB literal.
    public init(hex: UInt32, opacity: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}
