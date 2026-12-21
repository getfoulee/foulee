import FouleeDesignSystem
import SwiftUI
import Testing
import UIKit

/// The brand's bright shades stay readable on a light background (issue #599).
@Suite("Readable palette")
struct ReadablePaletteTests {
    /// The grouped background, the lightest a card sits on, and plain white.
    private static let lightBackgrounds: [UInt32] = [0xF2F2F7, 0xFFFFFF]

    private static let colors: [(String, Color)] = [
        ("green", ReadablePalette.green),
        ("cyan", ReadablePalette.cyan),
        ("orange", ReadablePalette.orange)
    ]

    @Test("Light mode reaches 3:1, the threshold for a figure or a ring")
    func lightMode() throws {
        let traits = UITraitCollection(userInterfaceStyle: .light)
        for (name, color) in Self.colors {
            for background in Self.lightBackgrounds {
                let ratio = try Self.contrast(color, on: background, traits: traits)
                #expect(ratio >= 3, "\(name) on \(String(background, radix: 16)): \(ratio)")
            }
        }
    }

    @Test("« Augmenter le contraste » reaches 4.5:1, the threshold for text")
    func increasedContrast() throws {
        let traits = UITraitCollection { traits in
            traits.userInterfaceStyle = .light
            traits.accessibilityContrast = .high
        }
        for (name, color) in Self.colors {
            for background in Self.lightBackgrounds {
                let ratio = try Self.contrast(color, on: background, traits: traits)
                #expect(ratio >= 4.5, "\(name) on \(String(background, radix: 16)): \(ratio)")
            }
        }
    }

    /// A card's glass, as the accessibility audit measured it (issue #658).
    private static let glass: UInt32 = 0xF2EDF4

    private static let textColors: [(String, Color)] = [
        ("green", ReadablePalette.greenText),
        ("orange", ReadablePalette.orangeText),
        ("cyan", ReadablePalette.cyanText),
        ("purple", ReadablePalette.purpleText),
        ("blue", ReadablePalette.blueText),
        ("indigo", ReadablePalette.indigoText)
    ]

    @Test(
        "Small text in a brand colour reaches 4.5:1 on the glass",
        arguments: [UIAccessibilityContrast.normal, .high]
    )
    func textShades(contrast: UIAccessibilityContrast) throws {
        let traits = UITraitCollection { traits in
            traits.userInterfaceStyle = .light
            traits.accessibilityContrast = contrast
        }
        for (name, color) in Self.textColors {
            for background in Self.lightBackgrounds + [Self.glass] {
                let ratio = try Self.contrast(color, on: background, traits: traits)
                #expect(ratio >= 4.5, "\(name) on \(String(background, radix: 16)): \(ratio)")
            }
        }
    }

    @Test("Dark mode keeps the bright shades")
    func darkMode() throws {
        let traits = UITraitCollection(userInterfaceStyle: .dark)
        #expect(try WCAGContrast.hex(ReadablePalette.green, traits: traits) == 0x30D158)
        #expect(try WCAGContrast.hex(ReadablePalette.orange, traits: traits) == 0xFF9F0A)
        let cyan = try WCAGContrast.hex(ReadablePalette.cyan, traits: traits)
        #expect(try cyan == WCAGContrast.hex(.cyan, traits: traits))
    }

    @Test("The metrics and the sports draw with the readable shades")
    func tokensUseThePalette() {
        #expect(MetricPalette.calories == ReadablePalette.orange)
        #expect(ActivityPalette.walk == ReadablePalette.cyan)
        #expect(ActivityPalette.run == ReadablePalette.orange)
        #expect(FouleeColor.success == ReadablePalette.green)
        #expect(FouleeColor.warning == ReadablePalette.orange)
    }

    private static func contrast(_ color: Color, on background: UInt32, traits: UITraitCollection) throws -> Double {
        try WCAGContrast.ratio(color, on: background, traits: traits)
    }
}
