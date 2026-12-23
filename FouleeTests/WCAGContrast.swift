import SwiftUI
import Testing
import UIKit

/// WCAG 2 contrast between a colour, resolved in some traits, and an opaque
/// background (#599, #1409).
nonisolated enum WCAGContrast {
    static func ratio(_ color: Color, on background: UInt32, traits: UITraitCollection) throws -> Double {
        let foreground = luminance(try components(color, traits: traits))
        let backdrop = luminance([background >> 16, background >> 8, background].map { Double($0 & 0xFF) / 255 })
        return (max(foreground, backdrop) + 0.05) / (min(foreground, backdrop) + 0.05)
    }

    static func components(_ color: Color, traits: UITraitCollection) throws -> [Double] {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        try #require(UIColor(color).resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        return [red, green, blue].map { Double($0) }
    }

    static func hex(_ color: Color, traits: UITraitCollection) throws -> UInt32 {
        try components(color, traits: traits).reduce(0) { ($0 << 8) | UInt32(($1 * 255).rounded()) }
    }

    /// On the main actor, which owns the traits the closure sets: a closure
    /// formed here inherits that isolation (#1494).
    @MainActor
    static func traits(_ style: UIUserInterfaceStyle, _ contrast: UIAccessibilityContrast = .normal) -> UITraitCollection {
        UITraitCollection { traits in
            traits.userInterfaceStyle = style
            traits.accessibilityContrast = contrast
        }
    }

    private static func luminance(_ rgb: [Double]) -> Double {
        let linear = rgb.map { $0 <= 0.040_45 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
}
