import Foundation

/// A quick amount to log (issue #355): the set glass, and three fixed sizes
/// around it. One tap still logs the set glass; these are a long press away
/// on the home, and laid out on the Hydratation screen.
nonisolated public struct HydrationServing: Identifiable, Equatable, Sendable {
    public var label: String
    public var systemImage: String
    public var milliliters: Int

    public var id: String { label }

    public init(label: String, systemImage: String, milliliters: Int) {
        self.label = label
        self.systemImage = systemImage
        self.milliliters = milliliters
    }

    /// Bottle size, unless the large glass already reaches it.
    public static let bottleML = 500

    /// Small glass, the set glass, large glass, bottle — smallest first, each
    /// rounded to 10 mL so the buttons read cleanly, or to the whole fluid
    /// ounce where `units` counts in them.
    public static func presets(glassML: Int, units: UnitSystem = .current) -> [HydrationServing] {
        let glass = max(glassML, 10)
        let large = rounded(Double(glass) * 1.6, units)
        let small = rounded(Double(glass) * 0.6, units)
        return [
            HydrationServing(label: kitText( "Petit verre"), systemImage: WaterGlyph.smallGlass, milliliters: small),
            HydrationServing(label: kitText( "Verre"), systemImage: WaterGlyph.glass, milliliters: glass),
            HydrationServing(label: kitText( "Grand verre"), systemImage: WaterGlyph.largeGlass, milliliters: large),
            HydrationServing(
                label: kitText( "Bouteille"),
                systemImage: WaterGlyph.bottle,
                milliliters: large < bottleML ? bottleML : rounded(Double(large) * 1.5, units)
            )
        ]
    }

    private static func rounded(_ milliliters: Double, _ units: UnitSystem) -> Int {
        switch units.volume {
        case .litres:
            max(Int((milliliters / 10).rounded()) * 10, 10)
        case .fluidOunces:
            VolumeUnit.millilitres(fluidOunces: max(Int((milliliters / VolumeUnit.millilitresPerFluidOunce).rounded()), 1))
        }
    }
}
