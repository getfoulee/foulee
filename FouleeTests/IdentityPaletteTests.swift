import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import Testing
import UIKit

/// The redesign's colours (#1409) stay readable where the iPhone draws them:
/// 4.5:1 for text, 3:1 for a ring, a bar or a large glyph.
@Suite("Identity palette")
struct IdentityPaletteTests {
    /// Ivoire, white, and a card's glass as the accessibility audit measured it.
    private static let lightBackgrounds: [UInt32] = [0xFBF7F0, 0xFFFFFF, 0xF2EDF4]
    /// The night under the screens, Encre, and a card on the night.
    private static let darkBackgrounds: [UInt32] = [0x17101F, 0x241731, 0x33263F]

    private static let textRoles: [(String, Color)] = [
        ("ink", FouleeColor.ink),
        ("secondaryText", FouleeColor.secondaryText),
        ("accent", FouleeColor.accentMid),
        ("minutesText", FouleeColor.minutesText),
        ("accentText", FouleeColor.accentText),
        ("danger", FouleeColor.danger)
    ]

    private static let graphicRoles: [(String, Color)] = [
        ("minutes", MetricID.minutes.tint),
        ("steps", MetricID.steps.tint)
    ]

    private static let looks: [(UIUserInterfaceStyle, UIAccessibilityContrast)] = [
        (.light, .normal), (.light, .high), (.dark, .normal), (.dark, .high)
    ]

    @Test("Text reaches 4.5:1 on every background of its mode", arguments: 0..<4)
    func text(look: Int) throws {
        try Self.check(Self.textRoles, look: look, threshold: 4.5)
    }

    @Test("A ring or a bar reaches 3:1 on every background of its mode", arguments: 0..<4)
    func graphics(look: Int) throws {
        try Self.check(Self.graphicRoles, look: look, threshold: 3)
    }

    @Test("Encre on Piste and on Soleil, the main buttons and the pause", arguments: 0..<4)
    func onAction(look: Int) throws {
        let (style, contrast) = Self.looks[look]
        let traits = WCAGContrast.traits(style, contrast)
        let ink = try WCAGContrast.hex(FouleeColor.onAction, traits: traits)
        for fill in [FouleeColor.action, FouleeColor.pausing] {
            let ratio = try WCAGContrast.ratio(fill, on: ink, traits: traits)
            let hex = try WCAGContrast.hex(fill, traits: traits)
            #expect(ratio >= 4.5, "on \(String(hex, radix: 16)): \(ratio)")
        }
    }

    @Test("What sits on the system's teal and orange reaches 4.5:1", arguments: 0..<4)
    func onSignal(look: Int) throws {
        let (style, contrast) = Self.looks[look]
        let traits = WCAGContrast.traits(style, contrast)
        for fill in [FouleeColor.water, FouleeColor.attention] {
            let hex = try WCAGContrast.hex(fill, traits: traits)
            let ratio = try WCAGContrast.ratio(FouleeColor.onSignal, on: hex, traits: traits)
            #expect(ratio >= 4.5, "on \(String(hex, radix: 16)): \(ratio)")
        }
    }

    /// The asset catalog's accent, which tints what the system draws, is
    /// Lilas copied by hand (#1469): it must stay `FouleeColor.accentMid`.
    @Test("The asset catalog's AccentColor is Lilas", arguments: 0..<4)
    func accentColorAsset(look: Int) throws {
        let (style, contrast) = Self.looks[look]
        let traits = WCAGContrast.traits(style, contrast)
        let asset = try #require(UIColor(named: "AccentColor"))
        let expected = try WCAGContrast.hex(FouleeColor.accentMid, traits: traits)
        #expect(try WCAGContrast.hex(Color(uiColor: asset), traits: traits) == expected)
    }

    @Test("Text on a quiet control's fill reaches 4.5:1", arguments: 0..<4)
    func onControlFill(look: Int) throws {
        let (style, contrast) = Self.looks[look]
        let traits = WCAGContrast.traits(style, contrast)
        let fill = try WCAGContrast.hex(FouleeColor.controlFill, traits: traits)
        let ratio = try WCAGContrast.ratio(FouleeColor.ink, on: fill, traits: traits)
        #expect(ratio >= 4.5, "on \(String(fill, radix: 16)): \(ratio)")
    }

    @Test("What sits on the Lilas fill reaches 4.5:1", arguments: 0..<4)
    func onAccent(look: Int) throws {
        let (style, contrast) = Self.looks[look]
        let traits = WCAGContrast.traits(style, contrast)
        let fill = try WCAGContrast.hex(FouleeColor.accentMid, traits: traits)
        let ratio = try WCAGContrast.ratio(FouleeColor.onAccent, on: fill, traits: traits)
        #expect(ratio >= 4.5, "on \(String(fill, radix: 16)): \(ratio)")
    }

    @Test("White reaches 4.5:1 on a Settings row's Lilas square")
    func settingsIcon() throws {
        let traits = WCAGContrast.traits(.light)
        #expect(try WCAGContrast.ratio(FouleeColor.accentEnd, on: 0xFFFFFF, traits: traits) >= 4.5)
    }

    @Test("The guide's colours, as the guide gives them")
    func guideColours() throws {
        let light = WCAGContrast.traits(.light)
        let dark = WCAGContrast.traits(.dark)
        #expect(try WCAGContrast.hex(FouleeColor.background, traits: light) == 0xFBF7F0)
        #expect(try WCAGContrast.hex(FouleeColor.ink, traits: light) == 0x241731)
        #expect(try WCAGContrast.hex(FouleeColor.action, traits: light) == 0xFF6036)
        #expect(try WCAGContrast.hex(FouleeColor.pausing, traits: light) == 0xFFE67B)
        #expect(try WCAGContrast.hex(FouleeColor.accentMid, traits: dark) == 0xC5AFFF)
    }

    private static func check(_ roles: [(String, Color)], look: Int, threshold: Double) throws {
        let (style, contrast) = looks[look]
        let traits = WCAGContrast.traits(style, contrast)
        for (name, color) in roles {
            for background in style == .dark ? darkBackgrounds : lightBackgrounds {
                let ratio = try WCAGContrast.ratio(color, on: background, traits: traits)
                #expect(ratio >= threshold, "\(name) on \(String(background, radix: 16)): \(ratio)")
            }
        }
    }
}
