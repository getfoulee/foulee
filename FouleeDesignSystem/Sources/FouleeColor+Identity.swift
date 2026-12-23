import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The redesign's identity (#1409), from the guide: Encre for text and dark
/// surfaces, Piste for starting and the minutes, Lilas for the steps, Soleil
/// for a pause, Ivoire for the light background.
///
/// Each role comes in four shades: light, dark, and both with « Augmenter le
/// contraste ». A text role reaches 4.5:1 on Ivoire, on white and on a card's
/// glass in light mode, and on the night background in dark mode; a ring or a
/// bar 3:1 (`IdentityPaletteTests`). The watch never draws with them: its
/// tokens keep the values they had (`FouleeColor`).
extension FouleeColor {
    // MARK: The guide's five colours

    /// Encre #241731: text, and the surfaces that are always dark.
    static let encre = Color(hex: 0x241731)
    /// Piste #FF6036: starting an outing, the minutes.
    static let piste = Color(hex: 0xFF6036)
    /// Lilas #C5AFFF: the steps.
    static let lilasBright = Color(hex: 0xC5AFFF)
    /// Soleil #FFE67B: a pause, progress.
    static let soleil = Color(hex: 0xFFE67B)

    // MARK: Text and background

    /// Text: Encre on Ivoire, Ivoire on the night.
    public static let ink = Color.identity(light: 0x241731, dark: 0xFBF7F0, lightContrast: 0x170E20, darkContrast: 0xFFFFFF)
    /// The quieter text — a unit, a caption, a date — in place of the system
    /// grey: Encre softened toward Ivoire, 6:1 on the glass in light mode,
    /// 6.6:1 on a dark card.
    public static let secondaryText = Color.identity(
        light: 0x5F566B,
        dark: 0xB8AEC4,
        lightContrast: 0x463B52,
        darkContrast: 0xDCD4E4
    )
    /// `secondaryText` in a view the watch shares, which keeps the system's
    /// hierarchical grey there.
    static var quietText: AnyShapeStyle {
        #if os(watchOS)
        AnyShapeStyle(.secondary)
        #else
        AnyShapeStyle(secondaryText)
        #endif
    }
    /// The screens' background: Ivoire, and a night deeper than Encre so a
    /// card in Encre still stands out on it.
    public static let background = Color.identity(
        light: 0xFBF7F0,
        dark: 0x17101F,
        lightContrast: 0xFBF7F0,
        darkContrast: 0x17101F
    )

    /// A surface that stays dark in every mode (#1410): the goal's card, the
    /// stop button. Encre itself; what sits on it reads the dark-mode shades.
    public static let inkSurface = encre
    /// Soleil on a dark surface or an illustration (#1416): the title over
    /// the Bilan's streak, 12:1 on Encre.
    public static let highlight = soleil

    // MARK: Actions

    /// The main action: Piste, in every mode.
    public static let action = piste
    /// Where `buttonGradient` ends, a touch deeper.
    static let actionDeep = Color(hex: 0xF2502A)
    /// A goal reached, said in words on a dark surface (#1418): Soleil,
    /// 13:1 on the night. The iPhone's live outing only; the watch keeps
    /// its green.
    public static let goalReached = soleil
    /// What sits on Piste or Soleil: Encre, 4.8:1 and 13:1.
    public static let onAction = encre
    /// The quiet controls (#1410): a round « × » or bell, a secondary pill.
    /// Ivoire a shade deeper, a plum a shade lighter than a dark card, under
    /// `ink` (12:1 and 11:1).
    public static let controlFill = Color.identity(
        light: 0xEFE9E2,
        dark: 0x33273F,
        lightContrast: 0xE2D9CF,
        darkContrast: 0x40324E
    )
    /// What sits on `accentGradient`: white on the deep Lilas of light mode,
    /// Encre on the pale one of dark mode.
    public static let onAccent = Color.identity(
        light: 0xFFFFFF,
        dark: 0x241731,
        lightContrast: 0xFFFFFF,
        darkContrast: 0x241731
    )

    /// What sits on the system's teal and orange fills, `water` and
    /// `attention` (#1460): « J'ai bu » and the hydration toast. White fell
    /// near 2.3:1 there; Encre reaches 6:1, and white takes over with
    /// « Augmenter le contraste » in light mode, where both fills darken.
    public static let onSignal = Color.identity(
        light: 0x241731,
        dark: 0x241731,
        lightContrast: 0xFFFFFF,
        darkContrast: 0x241731
    )

    // MARK: Metrics

    /// Lilas as a ring and as text: deepened in light mode, 4.6:1 on the glass.
    static let lilas = Color.identity(light: 0x7254D6, dark: 0xC5AFFF, lightContrast: 0x5E3FC4, darkContrast: 0xD9CCFF)
    /// The accent on small text (#1469), the role a screen names: Lilas on the
    /// iPhone, deepened to `lilasDeep` in light mode for 4.5:1 on the glass
    /// (#1409); the violet it always was on the watch.
    #if os(watchOS)
    public static let accentText = Color(.sRGB, red: 191 / 255, green: 90 / 255, blue: 242 / 255)
    #else
    public static let accentText = Color.identity(
        light: 0x6A4BD0,
        dark: 0xC5AFFF,
        lightContrast: 0x5E3FC4,
        darkContrast: 0xD9CCFF
    )
    #endif
    /// Where `accentGradient` ends.
    static let lilasDeep = Color.identity(light: 0x6A4BD0, dark: 0xB39BFF, lightContrast: 0x5E3FC4, darkContrast: 0xC5AFFF)
    /// The minutes: Piste, deepened in light mode to reach 3:1 on Ivoire.
    #if os(watchOS)
    public static let minutes = ReadablePalette.green
    #else
    public static let minutes = Color.identity(light: 0xE8521F, dark: 0xFF6036, lightContrast: 0xC2410C, darkContrast: 0xFF7A55)
    #endif
    /// The empty part of a track on `inkSurface` (#1411): Encre lit toward
    /// Lilas, so the track's whole course stays visible before it fills.
    public static let trackOnInk = Color(hex: 0x48374E)
    /// Where the minutes' ring ends.
    static let minutesDeep = Color.identity(light: 0xD8461A, dark: 0xF2502A, lightContrast: 0xB83A14, darkContrast: 0xFF6036)
    /// The minutes on small text: 5:1 on the glass in light mode.
    #if os(watchOS)
    public static let minutesText = ReadablePalette.greenText
    #else
    public static let minutesText = Color.identity(
        light: 0xB83A14,
        dark: 0xFF7A55,
        lightContrast: 0x9E3110,
        darkContrast: 0xFF8F6E
    )
    #endif
    /// The minutes on the widgets' night: their dark-mode shade.
    #if os(watchOS)
    public static let minutesBright = ReadablePalette.brightGreen
    #else
    public static let minutesBright = piste
    #endif
}

nonisolated extension Color {
    /// On the iPhone, `light` or `dark` with the colour scheme, or their
    /// `…Contrast` shade with « Augmenter le contraste ». Elsewhere, `dark`.
    static func identity(light: UInt32, dark: UInt32, lightContrast: UInt32, darkContrast: UInt32) -> Color {
        #if os(iOS)
        Color(UIColor { traits in
            let increased = traits.accessibilityContrast == .high
            let hex = traits.userInterfaceStyle == .dark
                ? (increased ? darkContrast : dark)
                : (increased ? lightContrast : light)
            return UIColor(Color(hex: hex))
        })
        #else
        Color(hex: dark)
        #endif
    }
}
