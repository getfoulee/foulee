import Foundation

/// The SF Symbol names that stand for water (#1339), in the one place every
/// target can compile, like `ActivityGlyph`: the kit names the quick amounts
/// (`HydrationServing`), and `FouleeIcon` re-exports the drops its screens
/// draw, so the drop of a glass is one name everywhere.
nonisolated public enum WaterGlyph {
    /// A small glass, and water still to drink.
    public static let smallGlass = "drop"
    /// The set glass, and water drunk.
    public static let glass = "drop.fill"
    public static let largeGlass = "drop.halffull"
    public static let bottle = "waterbottle.fill"
}
