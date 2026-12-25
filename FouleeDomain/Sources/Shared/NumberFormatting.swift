import Foundation

nonisolated public extension Double {
    /// `self` with `fractionDigits` decimals, no unit, in `locale`'s numerals —
    /// `1,5` in France, `1.5` in the US (issue #586). The whole app formats
    /// decimals this way, so the separator lives in one place.
    func decimalText(fractionDigits: Int = 1, locale: Locale = .app) -> String {
        formatted(.number.locale(locale).precision(.fractionLength(fractionDigits)))
    }
}

/// Millilitres rendered as litres with one decimal, no unit — e.g. `1,5`.
/// Callers append " L" where they want the unit. Always in litres, for that
/// reason: `volumeText(millilitres:units:locale:)` states the unit of the
/// region with the figure.
nonisolated public func litres(_ millilitres: Int, locale: Locale = .app) -> String {
    (Double(millilitres) / 1_000).decimalText(locale: locale)
}

nonisolated public extension Int {
    /// `self` grouped by thousands the way `locale` groups them — `4 218` in
    /// France, `4,218` in the US (issue #586). `FormatStyle` keeps its
    /// formatters cached, which matters: this runs on every render of the step
    /// counters.
    func groupedText(locale: Locale = .app) -> String {
        formatted(.number.locale(locale))
    }

    /// `self` per cent, spaced the way `locale` writes it — « 45 % » with a
    /// narrow no-break space in France, « 45% » in the US (issue #1302).
    /// Foundation puts a full no-break space before the sign; French
    /// typography wants the narrow one, as before « : » or « ; ».
    func percentText(locale: Locale = .app) -> String {
        formatted(.percent.locale(locale)).replacingOccurrences(of: "\u{00A0}%", with: "\u{202F}%")
    }
}

/// What stands in for a figure nobody measured: a dash, never a zero. The
/// words VoiceOver says in its place come from the caller.
nonisolated public let unknownFigureText = "—"
