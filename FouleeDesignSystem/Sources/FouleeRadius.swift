import CoreGraphics

/// The corner radii of every rounded surface (#1339): five steps, from the
/// screen's opening card down to a settings row's icon. A surface takes the
/// step of its role, never a radius of its own.
nonisolated public enum FouleeRadius {
    /// The card a screen opens on: the home's ring, a workout's hero, the
    /// map of an outing.
    public static let hero: CGFloat = 28
    /// A glass card: the one way a screen groups its content.
    public static let card: CGFloat = 22
    /// A surface inside a card or a row of its own: a tile, a thumbnail, a
    /// choice, a banner.
    public static let inner: CGFloat = 16
    /// A small surface: a badge, a chip, a tile on the wrist.
    public static let chip: CGFloat = 12
    /// The coloured square behind a row's icon.
    public static let icon: CGFloat = 9
}
