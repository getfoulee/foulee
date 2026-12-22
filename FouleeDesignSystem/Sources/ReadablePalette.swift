import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The brand's bright shades, kept readable on a light background (issue #599).
///
/// They are made for a dark screen: on white, the minutes' green, the walk's
/// cyan and the orange fall near 2:1, under the 3:1 a figure or a ring needs.
/// Light mode takes a deeper shade of the same hue, at least 3:1 on the grouped
/// background, and « Augmenter le contraste » a deeper one still, at least
/// 4.5:1, the threshold for text. Dark mode keeps the bright shade, and so
/// does the watch, whose screen is always dark.
nonisolated public enum ReadablePalette {
    /// Minutes, success, hiking.
    public static let green = Color.readable(
        dark: brightGreen,
        light: 0x239F42,
        increasedContrast: 0x1C7F35
    )
    /// Walking. The system cyan in dark mode, as before.
    public static let cyan = Color.readable(dark: .cyan, light: 0x0097B7, increasedContrast: 0x007891)
    /// Calories, warnings, running, the streak.
    public static let orange = Color.readable(
        dark: brightOrange,
        light: 0xD96C00,
        increasedContrast: 0xA84E00
    )

    /// The dark-mode shades, in every mode: for a surface that is always
    /// dark, the widgets' `FouleeColor.nightGradient` (#725).
    public static let brightGreen = Color(.sRGB, red: 48 / 255, green: 209 / 255, blue: 88 / 255)
    public static let brightOrange = Color(.sRGB, red: 255 / 255, green: 159 / 255, blue: 10 / 255)

    // MARK: Small text (issue #658)

    // A brand colour on small text — a tile's label, a chip, a selected day.
    // Text needs 4.5:1, on a card's glass and on a chip's own tint, where the
    // shades above reach 3:1: light mode takes a deeper one still, the same
    // with « Augmenter le contraste ». Dark mode keeps the bright shade.

    public static let greenText = Color.readable(
        dark: brightGreen,
        light: 0x15632A,
        increasedContrast: 0x15632A
    )
    public static let orangeText = Color.readable(
        dark: brightOrange,
        light: 0x894000,
        increasedContrast: 0x894000
    )
    /// Walking and the slopes, on text (#1337).
    public static let cyanText = Color.readable(dark: .cyan, light: 0x006577, increasedContrast: 0x006577)
    /// Steps, and the accent on text: Lilas on the iPhone (#1409), the
    /// violet it always was on the watch.
    #if os(watchOS)
    public static let purpleText = Color(.sRGB, red: 191 / 255, green: 90 / 255, blue: 242 / 255)
    #else
    public static let purpleText = Color.identity(
        light: 0x6A4BD0,
        dark: 0xC5AFFF,
        lightContrast: 0x5E3FC4,
        darkContrast: 0xD9CCFF
    )
    #endif
    public static let blueText = Color.readable(
        dark: Color(.sRGB, red: 10 / 255, green: 132 / 255, blue: 255 / 255),
        light: 0x0050A5,
        increasedContrast: 0x0050A5
    )
    /// The rest day's indigo.
    public static let indigoText = Color.readable(
        dark: Color(.sRGB, red: 94 / 255, green: 92 / 255, blue: 230 / 255),
        light: 0x3230DF,
        increasedContrast: 0x3230DF
    )
}

nonisolated extension Color {
    /// `dark` in dark mode and on the watch; in light mode, `light`, or
    /// `increasedContrast` when « Augmenter le contraste » is on.
    static func readable(dark: Color, light: UInt32, increasedContrast: UInt32) -> Color {
        #if os(iOS)
        Color(UIColor { traits in
            guard traits.userInterfaceStyle != .dark else { return UIColor(dark).resolvedColor(with: traits) }
            return UIColor(rgb: traits.accessibilityContrast == .high ? increasedContrast : light)
        })
        #else
        dark
        #endif
    }
}

#if os(iOS)
nonisolated private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
#endif
